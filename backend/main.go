package main

import (
	"context"
	"log"
	"time"

	"github.com/gin-gonic/gin"
	"go.mongodb.org/mongo-driver/bson"
	"go.mongodb.org/mongo-driver/mongo"
	"go.mongodb.org/mongo-driver/mongo/options"

	"RayChatFlutter/backend/handlers"
)

var (
	client *mongo.Client
)

func main() {
	// Ganti string di bawah ini dengan Connection String dari MongoDB Atlas jika ingin menggunakan Cloud
	// Atau biarkan tetap localhost jika menggunakan MongoDB yang terinstal di laptop
	mongoURI := "mongodb://localhost:27017"

	// Initialize MongoDB client
	ctx, cancel := context.WithTimeout(context.Background(), 10*time.Second)
	defer cancel()

	var err error
	client, err = mongo.Connect(ctx, options.Client().ApplyURI(mongoURI))
	if err != nil {
		log.Fatalf("Failed to connect to MongoDB: %v", err)
	}
	defer client.Disconnect(context.Background())

	// Ping MongoDB to verify connection
	err = client.Ping(ctx, nil)
	if err != nil {
		log.Fatalf("Could not ping MongoDB: %v. Make sure MongoDB is running!", err)
	}

	// Initialize Gin router
	r := gin.Default()

	// Logger to see incoming requests
	r.Use(gin.Logger())
	r.Use(gin.Recovery())

	// Add CORS middleware
	r.Use(func(c *gin.Context) {
		log.Printf("Request: %s %s from %s", c.Request.Method, c.Request.URL.Path, c.ClientIP())
		c.Writer.Header().Set("Access-Control-Allow-Origin", "*")
		c.Writer.Header().Set("Access-Control-Allow-Methods", "POST, GET, OPTIONS, PUT, DELETE")
		c.Writer.Header().Set("Access-Control-Allow-Headers", "Accept, Content-Type, Content-Length, Accept-Encoding, X-CSRF-Token, Authorization")
		if c.Request.Method == "OPTIONS" {
			c.AbortWithStatus(204)
			return
		}
		c.Next()
	})

	// Initialize database
	db := client.Database("chat_db")

	// Create Indexes (Opsional tapi disarankan untuk kecepatan)
	_, _ = db.Collection("users").Indexes().CreateOne(context.Background(), mongo.IndexModel{
		Keys:    bson.M{"email": 1},
		Options: options.Index().SetUnique(true),
	})
	_, _ = db.Collection("messages").Indexes().CreateOne(context.Background(), mongo.IndexModel{
		Keys: bson.M{"created_at": 1},
	})

	// API routes
	api := r.Group("/api")
	handlers.InitAuthHandlers(api, db)
	handlers.InitMessageHandlers(api, db)

	// Start server
	log.Println("Starting server on :8080...")
	r.Run(":8080")
}
