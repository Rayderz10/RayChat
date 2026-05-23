package handlers

import (
	"bytes"
	"encoding/base64"
	"encoding/json"
	"fmt"
	"io"
	"mime/multipart"
	"net/http"
	"os"
	"time"

	"github.com/gin-gonic/gin"
	"go.mongodb.org/mongo-driver/bson"
	"go.mongodb.org/mongo-driver/mongo"
	"go.mongodb.org/mongo-driver/mongo/options"
)

// Get Groq API Key from environment variable
var groqKey = os.Getenv("GROQ_API_KEY")

type Message struct {
	ID             string    `bson:"id" json:"id"`
	SenderID       string    `bson:"sender_id" json:"sender_id"`
	ReceiverID     string    `bson:"receiver_id" json:"receiver_id"`
	MessageType    string    `bson:"message_type" json:"message_type"`
	Content        string    `bson:"content" json:"content"`
	TranscriptText string    `bson:"transcript_text" json:"transcript_text"`
	CreatedAt      time.Time `bson:"created_at" json:"created_at"`
}

type ConversationSummary struct {
	OtherUser   User     `json:"other_user"`
	LastMessage *Message `json:"last_message"`
	UnreadCount int      `json:"unread_count"`
}

func InitMessageHandlers(router *gin.RouterGroup, database *mongo.Database) {
	db = database

	protected := router.Group("/")
	protected.Use(AuthMiddleware())
	{
		protected.POST("/messages", SendMessage)
		protected.GET("/messages/:receiver_id", GetMessages)
		protected.GET("/messages/recent", GetRecentMessages)
		protected.DELETE("/conversations/:other_id", DeleteConversation)
		protected.GET("/conversations", GetConversations)
	}
}

func callGroqWhisperAPI(base64Audio string) (string, error) {
	if groqKey == "MASUKKAN_API_KEY_GROQ_ANDA_DI_SINI" || groqKey == "" {
		return "", fmt.Errorf("API Key Groq belum dikonfigurasi")
	}

	// 1. Decode base64 to bytes
	audioBytes, err := base64.StdEncoding.DecodeString(base64Audio)
	if err != nil {
		return "", err
	}

	// 2. Save to temporary file
	tempFile, err := os.CreateTemp("", "voice_note_*.m4a")
	if err != nil {
		return "", err
	}
	defer os.Remove(tempFile.Name())
	defer tempFile.Close()

	if _, err := tempFile.Write(audioBytes); err != nil {
		return "", err
	}

	// 3. Prepare multipart request for Groq
	body := &bytes.Buffer{}
	writer := multipart.NewWriter(body)

	part, err := writer.CreateFormFile("file", tempFile.Name())
	if err != nil {
		return "", err
	}

	fileHandle, err := os.Open(tempFile.Name())
	if err != nil {
		return "", err
	}
	defer fileHandle.Close()

	if _, err := io.Copy(part, fileHandle); err != nil {
		return "", err
	}

	_ = writer.WriteField("model", "whisper-large-v3")
	_ = writer.WriteField("language", "id") // Bahasa Indonesia
	_ = writer.WriteField("response_format", "json")
	writer.Close()

	// 4. Send request to Groq Cloud
	req, err := http.NewRequest("POST", "https://api.groq.com/openai/v1/audio/transcriptions", body)
	if err != nil {
		return "", err
	}

	req.Header.Set("Authorization", "Bearer "+groqKey)
	req.Header.Set("Content-Type", writer.FormDataContentType())

	client := &http.Client{Timeout: 30 * time.Second}
	resp, err := client.Do(req)
	if err != nil {
		return "", err
	}
	defer resp.Body.Close()

	if resp.StatusCode != http.StatusOK {
		respBody, _ := io.ReadAll(resp.Body)
		return "", fmt.Errorf("Groq API Error: %s", string(respBody))
	}

	var result struct {
		Text string `json:"text"`
	}
	if err := json.NewDecoder(resp.Body).Decode(&result); err != nil {
		return "", err
	}

	return result.Text, nil
}

func SendMessage(c *gin.Context) {
	var req struct {
		ReceiverID  string `json:"receiver_id"`
		MessageType string `json:"message_type"`
		Content     string `json:"content"`
	}
	if err := c.ShouldBindJSON(&req); err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": "Invalid request"})
		return
	}

	senderID := c.GetString("user_id")

	transcript := ""
	if req.MessageType == "voice" {
		t, err := callGroqWhisperAPI(req.Content)
		if err != nil {
			fmt.Printf("Groq Whisper Error: %v\n", err)
			transcript = "[Gagal transkripsi: " + err.Error() + "]"
		} else {
			transcript = t
		}
	}

	message := Message{
		ID:             time.Now().Format("20060102150405"),
		SenderID:       senderID,
		ReceiverID:     req.ReceiverID,
		MessageType:    req.MessageType,
		Content:        req.Content,
		TranscriptText: transcript,
		CreatedAt:      time.Now(),
	}
	collection := db.Collection("messages")
	_, err := collection.InsertOne(c, message)
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "Failed to send message"})
		return
	}

	c.JSON(http.StatusOK, message)
}

func DeleteConversation(c *gin.Context) {
	otherID := c.Param("other_id")
	userID := c.GetString("user_id")
	collection := db.Collection("messages")

	filter := bson.M{
		"$or": []bson.M{
			{"sender_id": userID, "receiver_id": otherID},
			{"sender_id": otherID, "receiver_id": userID},
		},
	}

	_, err := collection.DeleteMany(c, filter)
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "Failed to delete conversation"})
		return
	}

	c.JSON(http.StatusOK, gin.H{"message": "Conversation deleted successfully"})
}

func GetRecentMessages(c *gin.Context) {
	userID := c.GetString("user_id")
	collection := db.Collection("messages")

	oneMinuteAgo := time.Now().Add(-1 * time.Minute)
	cursor, err := collection.Find(c, bson.M{
		"receiver_id": userID,
		"created_at":  bson.M{"$gte": oneMinuteAgo},
	})
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "Failed to fetch recent messages"})
		return
	}
	defer cursor.Close(c)

	var messages []Message = []Message{}
	if err := cursor.All(c, &messages); err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "Failed to parse messages"})
		return
	}

	c.JSON(http.StatusOK, messages)
}

func GetMessages(c *gin.Context) {
	receiverID := c.Param("receiver_id")
	senderID := c.GetString("user_id")
	collection := db.Collection("messages")

	cursor, err := collection.Find(c, bson.M{
		"$or": []bson.M{
			{"sender_id": senderID, "receiver_id": receiverID},
			{"sender_id": receiverID, "receiver_id": senderID},
		},
	}, options.Find().SetSort(bson.M{"created_at": 1}))

	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "Failed to fetch messages"})
		return
	}
	defer cursor.Close(c)

	var messages []Message = []Message{}
	if err := cursor.All(c, &messages); err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "Failed to parse messages"})
		return
	}

	c.JSON(http.StatusOK, messages)
}

func GetConversations(c *gin.Context) {
	userID := c.GetString("user_id")

	userColl := db.Collection("users")
	msgColl := db.Collection("messages")

	cursor, err := userColl.Find(c, bson.M{"id": bson.M{"$ne": userID}})
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "Failed to fetch users"})
		return
	}
	defer cursor.Close(c)

	var summaries []ConversationSummary = []ConversationSummary{}

	for cursor.Next(c) {
		var otherUser User
		cursor.Decode(&otherUser)

		var lastMsg Message
		err := msgColl.FindOne(c, bson.M{
			"$or": []bson.M{
				{"sender_id": userID, "receiver_id": otherUser.ID},
				{"sender_id": otherUser.ID, "receiver_id": userID},
			},
		}, options.FindOne().SetSort(bson.M{"created_at": -1})).Decode(&lastMsg)

		summary := ConversationSummary{
			OtherUser: otherUser,
		}

		if err == nil {
			summary.LastMessage = &lastMsg
		}

		summaries = append(summaries, summary)
	}

	c.JSON(http.StatusOK, summaries)
}
