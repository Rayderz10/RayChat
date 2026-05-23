package handlers

import (
	"fmt"
	"net/http"
	"strings"
	"time"

	"github.com/gin-gonic/gin"
	"github.com/golang-jwt/jwt/v4"
	"golang.org/x/crypto/bcrypt"
	"go.mongodb.org/mongo-driver/bson"
	"go.mongodb.org/mongo-driver/mongo"
)

var (
	jwtSecret = []byte("your_jwt_secret")
	db        *mongo.Database
)

type User struct {
	ID       string    `bson:"id" json:"id"`
	Email    string    `bson:"email" json:"email"`
	Username string    `bson:"username" json:"username"`
	Password string    `bson:"hashed_password" json:"-"`
	Friends  []string  `bson:"friends" json:"friends"`
	Created  time.Time `bson:"created_at" json:"created_at"`
}

type AuthResponse struct {
	AccessToken string `json:"access_token"`
	TokenType   string `json:"token_type"`
	User        User   `json:"user"`
}

func InitAuthHandlers(router *gin.RouterGroup, database *mongo.Database) {
	db = database

	router.POST("/auth/register", Register)
	router.POST("/auth/login", Login)

	// Protected routes
	protected := router.Group("/")
	protected.Use(AuthMiddleware())
	{
		protected.GET("/auth/me", GetMe)
		protected.GET("/users", GetUsers)
		protected.GET("/users/:user_id", GetUserByID)
		protected.GET("/users/search", SearchUsers)
		protected.POST("/users/add-friend", AddFriend)
		protected.POST("/users/remove-friend", RemoveFriend)
	}
}

func AuthMiddleware() gin.HandlerFunc {
	return func(c *gin.Context) {
		authHeader := c.GetHeader("Authorization")
		if authHeader == "" {
			c.JSON(http.StatusUnauthorized, gin.H{"error": "Authorization header is required"})
			c.Abort()
			return
		}

		parts := strings.Split(authHeader, " ")
		if len(parts) != 2 || parts[0] != "Bearer" {
			c.JSON(http.StatusUnauthorized, gin.H{"error": "Invalid authorization format"})
			c.Abort()
			return
		}

		tokenString := parts[1]
		token, err := jwt.Parse(tokenString, func(token *jwt.Token) (interface{}, error) {
			if _, ok := token.Method.(*jwt.SigningMethodHMAC); !ok {
				return nil, fmt.Errorf("unexpected signing method: %v", token.Header["alg"])
			}
			return jwtSecret, nil
		})

		if err != nil || !token.Valid {
			c.JSON(http.StatusUnauthorized, gin.H{"error": "Invalid or expired token"})
			c.Abort()
			return
		}

		claims, ok := token.Claims.(jwt.MapClaims)
		if !ok {
			c.JSON(http.StatusUnauthorized, gin.H{"error": "Invalid token claims"})
			c.Abort()
			return
		}

		c.Set("user_id", claims["sub"])
		c.Next()
	}
}

func Register(c *gin.Context) {
	var req struct {
		Email    string `json:"email"`
		Password string `json:"password"`
		Username string `json:"username"`
	}
	if err := c.ShouldBindJSON(&req); err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": "Invalid request"})
		return
	}

	collection := db.Collection("users")
	var existing User
	err := collection.FindOne(c, bson.M{"email": req.Email}).Decode(&existing)
	if err == nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": "Email already registered"})
		return
	}

	hashedPassword, err := bcrypt.GenerateFromPassword([]byte(req.Password), bcrypt.DefaultCost)
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "Failed to hash password"})
		return
	}

	user := User{
		ID:       time.Now().Format("20060102150405"),
		Email:    req.Email,
		Username: req.Username,
		Password: string(hashedPassword),
		Friends:  []string{},
		Created:  time.Now(),
	}
	_, err = collection.InsertOne(c, user)
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "Failed to create user"})
		return
	}

	token := jwt.NewWithClaims(jwt.SigningMethodHS256, jwt.MapClaims{
		"sub": user.ID,
		"exp": time.Now().Add(time.Hour * 24).Unix(),
	})
	tokenString, err := token.SignedString(jwtSecret)
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "Failed to generate token"})
		return
	}

	c.JSON(http.StatusOK, AuthResponse{
		AccessToken: tokenString,
		TokenType:   "bearer",
		User:        user,
	})
}

func Login(c *gin.Context) {
	var req struct {
		Email    string `json:"email"`
		Password string `json:"password"`
	}
	if err := c.ShouldBindJSON(&req); err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": "Invalid request"})
		return
	}

	collection := db.Collection("users")
	var user User
	err := collection.FindOne(c, bson.M{"email": req.Email}).Decode(&user)
	if err != nil {
		c.JSON(http.StatusUnauthorized, gin.H{"error": "Invalid email or password"})
		return
	}

	if err := bcrypt.CompareHashAndPassword([]byte(user.Password), []byte(req.Password)); err != nil {
		c.JSON(http.StatusUnauthorized, gin.H{"error": "Invalid email or password"})
		return
	}

	token := jwt.NewWithClaims(jwt.SigningMethodHS256, jwt.MapClaims{
		"sub": user.ID,
		"exp": time.Now().Add(time.Hour * 24).Unix(),
	})
	tokenString, err := token.SignedString(jwtSecret)
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "Failed to generate token"})
		return
	}

	c.JSON(http.StatusOK, AuthResponse{
		AccessToken: tokenString,
		TokenType:   "bearer",
		User:        user,
	})
}

func GetMe(c *gin.Context) {
	userID := c.GetString("user_id")
	collection := db.Collection("users")

	var user User
	err := collection.FindOne(c, bson.M{"id": userID}).Decode(&user)
	if err != nil {
		c.JSON(http.StatusNotFound, gin.H{"error": "User not found"})
		return
	}

	c.JSON(http.StatusOK, user)
}

func GetUserByID(c *gin.Context) {
	userID := c.Param("user_id")
	collection := db.Collection("users")

	var user User
	err := collection.FindOne(c, bson.M{"id": userID}).Decode(&user)
	if err != nil {
		c.JSON(http.StatusNotFound, gin.H{"error": "User not found"})
		return
	}

	c.JSON(http.StatusOK, user)
}

func GetUsers(c *gin.Context) {
	userID := c.GetString("user_id")
	collection := db.Collection("users")

	// Ambil data user saat ini untuk melihat daftar teman
	var me User
	err := collection.FindOne(c, bson.M{"id": userID}).Decode(&me)
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "User not found"})
		return
	}

	// Ambil semua user yang ada di daftar teman
	if len(me.Friends) == 0 {
		c.JSON(http.StatusOK, []User{})
		return
	}

	cursor, err := collection.Find(c, bson.M{"id": bson.M{"$in": me.Friends}})
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "Failed to fetch friends"})
		return
	}
	defer cursor.Close(c)

	var users []User = []User{}
	if err := cursor.All(c, &users); err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "Failed to parse friends"})
		return
	}

	c.JSON(http.StatusOK, users)
}

func SearchUsers(c *gin.Context) {
	query := c.Query("q")
	userID := c.GetString("user_id")
	collection := db.Collection("users")

	if query == "" {
		c.JSON(http.StatusOK, []User{})
		return
	}

	// Cari berdasarkan email atau username, kecualikan diri sendiri
	filter := bson.M{
		"id": bson.M{"$ne": userID},
		"$or": []bson.M{
			{"email": bson.M{"$regex": query, "$options": "i"}},
			{"username": bson.M{"$regex": query, "$options": "i"}},
		},
	}

	cursor, err := collection.Find(c, filter)
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "Search failed"})
		return
	}
	defer cursor.Close(c)

	var users []User = []User{}
	if err := cursor.All(c, &users); err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "Failed to parse search results"})
		return
	}

	c.JSON(http.StatusOK, users)
}

func AddFriend(c *gin.Context) {
	var req struct {
		FriendID string `json:"friend_id"`
	}
	if err := c.ShouldBindJSON(&req); err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": "Invalid request"})
		return
	}

	userID := c.GetString("user_id")
	collection := db.Collection("users")

	// 1. Tambahkan teman ke user saat ini
	_, err := collection.UpdateOne(c, bson.M{"id": userID}, bson.M{
		"$addToSet": bson.M{"friends": req.FriendID},
	})
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "Failed to add friend"})
		return
	}

	// 2. Tambahkan user saat ini ke teman (agar 2 arah)
	_, err = collection.UpdateOne(c, bson.M{"id": req.FriendID}, bson.M{
		"$addToSet": bson.M{"friends": userID},
	})
	if err != nil {
		c.JSON(http.StatusInternalServerError, gin.H{"error": "Failed to add back friend"})
		return
	}

	c.JSON(http.StatusOK, gin.H{"message": "Friend added successfully"})
}

func RemoveFriend(c *gin.Context) {
	var req struct {
		FriendID string `json:"friend_id"`
	}
	if err := c.ShouldBindJSON(&req); err != nil {
		c.JSON(http.StatusBadRequest, gin.H{"error": "Invalid request"})
		return
	}

	userID := c.GetString("user_id")
	fmt.Printf("DEBUG: User %s mencoba menghapus teman %s\n", userID, req.FriendID)
	collection := db.Collection("users")

	// 1. Hapus teman dari user saat ini
	res1, err := collection.UpdateOne(c, bson.M{"id": userID}, bson.M{
		"$pull": bson.M{"friends": req.FriendID},
	})
	if err != nil {
		fmt.Printf("DEBUG: Error hapus dari pengirim: %v\n", err)
		c.JSON(http.StatusInternalServerError, gin.H{"error": "Failed to remove friend"})
		return
	}
	fmt.Printf("DEBUG: Matched %v, Modified %v pada pengirim\n", res1.MatchedCount, res1.ModifiedCount)

	// 2. Hapus user saat ini dari teman (dua arah)
	res2, err := collection.UpdateOne(c, bson.M{"id": req.FriendID}, bson.M{
		"$pull": bson.M{"friends": userID},
	})
	if err != nil {
		fmt.Printf("DEBUG: Error hapus dari penerima: %v\n", err)
		c.JSON(http.StatusInternalServerError, gin.H{"error": "Failed to remove back friend"})
		return
	}
	fmt.Printf("DEBUG: Matched %v, Modified %v pada penerima\n", res2.MatchedCount, res2.ModifiedCount)

	c.JSON(http.StatusOK, gin.H{"message": "Friend removed successfully"})
}
