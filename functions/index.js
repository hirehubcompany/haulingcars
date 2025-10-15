const { onDocumentCreated, onDocumentUpdated } = require("firebase-functions/v2/firestore");
const { initializeApp } = require("firebase-admin/app");
const { getMessaging } = require("firebase-admin/messaging");

initializeApp();

const messaging = getMessaging();

/**
 * 🆕 1. Notify Drivers of New Ride Request
 * Trigger: A new ride document is created in /rides/{rideId}
 */
exports.notifyNewRide = onDocumentCreated("rides/{rideId}", async (event) => {
  const data = event.data?.data();
  if (!data) return console.log("❌ No data found for new ride");

  const message = {
    notification: {
      title: "🚗 New Ride Request",
      body: `Pickup: ${data.pickupLocation} → Drop: ${data.dropoffLocation}`,
    },
    topic: "drivers", // All drivers subscribed in Flutter will receive this
    android: { priority: "high" },
  };

  try {
    await messaging.send(message);
    console.log("✅ Sent new ride notification to drivers");
  } catch (error) {
    console.error("❌ Error sending new ride notification:", error);
  }
});


/**
 * ❌ 2. Notify Ride Cancelled
 * Trigger: Ride document updated and status becomes "cancelled"
 */
exports.notifyRideCancelled = onDocumentUpdated("rides/{rideId}", async (event) => {
  const before = event.data?.before?.data();
  const after = event.data?.after?.data();
  if (!before || !after) return console.log("❌ Missing ride data in cancel trigger");

  if (before.status !== "cancelled" && after.status === "cancelled") {
    const message = {
      notification: {
        title: "❌ Ride Cancelled",
        body: `Your ride from ${after.pickupLocation} was cancelled.`,
      },
      topic: `ride_${event.params.rideId}`,
      android: { priority: "high" },
    };

    try {
      await messaging.send(message);
      console.log(`🚫 Ride cancellation notification sent for ${event.params.rideId}`);
    } catch (error) {
      console.error("❌ Error sending cancellation notification:", error);
    }
  }
});


/**
 * ✅ 3. Notify Ride Completed
 * Trigger: Ride document updated and status becomes "completed"
 */
exports.notifyRideCompleted = onDocumentUpdated("rides/{rideId}", async (event) => {
  const before = event.data?.before?.data();
  const after = event.data?.after?.data();
  if (!before || !after) return console.log("❌ Missing ride data in completion trigger");

  if (before.status !== "completed" && after.status === "completed") {
    const message = {
      notification: {
        title: "✅ Ride Completed",
        body: `Your ride from ${after.pickupLocation} to ${after.dropoffLocation} is complete!`,
      },
      topic: `ride_${event.params.rideId}`,
      android: { priority: "high" },
    };

    try {
      await messaging.send(message);
      console.log(`🏁 Ride completion notification sent for ${event.params.rideId}`);
    } catch (error) {
      console.error("❌ Error sending completion notification:", error);
    }
  }
});


/**
 * 👋 4. Welcome Notification — Trigger when a new user registers
 */
exports.sendWelcomeNotification = onDocumentCreated("users/{userId}", async (event) => {
  const data = event.data?.data();
  if (!data) return console.log("❌ No user data found");

  const token = data.fcmToken;
  if (!token) {
    console.log("⚠️ No FCM token for user:", data.email);
    return null;
  }

  const message = {
    token: token,
    notification: {
      title: "🎉 Welcome to E-Oka!",
      body: `Hello ${data.fullName}! Your account has been created successfully.`,
    },
    android: { priority: "high" },
  };

  try {
    await messaging.send(message);
    console.log("✅ Welcome notification sent to:", data.email);
  } catch (error) {
    console.error("❌ Error sending welcome notification:", error);
  }

  return null;
});
