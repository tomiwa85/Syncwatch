# SyncWatch 🎬

**SyncWatch** is a powerful cross-platform application (Windows & Android) designed to bring the "movie night" experience to the digital realm. It allows friends to watch local video files together in perfect synchronization, featuring real-time room management, chat, and integrated voice/video calling.

![Flutter](https://img.shields.io/badge/Flutter-%2302569B.svg?style=for-the-badge&logo=Flutter&logoColor=white)
![NodeJS](https://img.shields.io/badge/node.js-6DA55F?style=for-the-badge&logo=node.js&logoColor=white)
![Firebase](https://img.shields.io/badge/firebase-%23039BE5.svg?style=for-the-badge&logo=firebase)

---

## 🚀 Features

-   **⏱️ Perfect Synchronization**: Play, pause, and seek actions are mirrored instantly across all connected clients.
-   **🏠 Room System**: secure and easy-to-use room management. Create a private room or join via ID.
-   **💬 Real-time Chat**: Integrated text chat with persistent history for the session.
-   **📞 Voice & Video Calls**: Built-in WebRTC support allows you to see and hear your friends while watching.
-   **📱 Cross-Platform**:
    -   **Windows**: Desktop-optimized experience with window management.
    -   **Android**: Mobile-ready for watching on the go.
-   **🔐 Secure Auth**: Robust user authentication powered by Firebase.

---

## 🏗️ Architecture

SyncWatch operates on a Client-Server model:

-   **Client (Flutter)**: Handles the UI, video playback (via `media_kit`), and WebRTC/WebSocket connections.
-   **Server (Node.js)**: Manages room state, synchronizes playback events via `Socket.io`, and acts as a signaling server for WebRTC calls.

---

## 🛠️ Getting Started

### Prerequisites

-   [Flutter SDK](https://docs.flutter.dev/get-started/install) (3.7.0+)
-   [Node.js](https://nodejs.org/) (16.0.0+)
-   A **Firebase Project** with Authentication (Email/Password) and Firestore enabled.

---

### 1. Server Setup 🖥️

The backend handles real-time synchronization.

1.  Navigate to the server directory:
    ```bash
    cd server
    ```
2.  Install dependencies:
    ```bash
    npm install
    ```
3.  Start the server:
    ```bash
    npm start
    ```
    > **Note**: By default, the server runs on port `3000`.

---

### 2. Client Setup 📱

The frontend application built with Flutter.

1.  Navigate to the client directory:
    ```bash
    cd client
    ```
2.  Install dependencies:
    ```bash
    flutter pub get
    ```

#### 🔑 Configuration (Crucial Step)

Since this project uses Firebase, you must provide your own configuration files.

**For Android:**
1.  Go to your Firebase Console > Project Settings > Your Apps > Android.
2.  Download `google-services.json`.
3.  Place it in: `client/android/app/google-services.json`.

**For Windows:**
1.  Go to your Firebase Console > Project Settings > Your Apps > Web (or create one).
2.  Copy the configuration object (API Key, App ID, etc.).
3.  Open `client/lib/firebase_options.dart`.
4.  Update the `windows` static constant with your keys.

   > *Note: If `firebase_options.dart` does not exist, you can generate it using the `flutterfire` CLI.*

#### 🌐 Networking
If you are running the server locally and testing on an actual Android device:
1.  Ensure your PC and Android device are on the **same Wi-Fi network**.
2.  Find your PC's local IP address (e.g., `192.168.1.5`).
3.  In the app's Login screen, click the **Settings (⚙️)** icon.
4.  Enter `http://<YOUR_PC_IP>:3000` as the Server URL.

---

### 3. Running the App ▶️

**Windows:**
```bash
flutter run -d windows
```

**Android:**
```bash
flutter run -d <device_id>
```

---

## 📖 Usage Guide

1.  **Sign Up/In**: Create an account using email/password.
2.  **Home Screen**:
    -   **Create Room**: Generates a unique Room ID. You become the host.
    -   **Join Room**: Enter a Room ID to join a friend.
3.  **Lobby**: Wait for friends. The host selects the video file.
    -   *Important*: All participants must have the **exact same video file** on their devices.
4.  **Player**:
    -   Screen auto-syncs.
    -   Use the **Call** button (📞) to start a voice/video call.
    -   Use the **Chat** button (💬) to toggle the chat overlay.

---

## ❓ Troubleshooting

-   **"Connection Refused"**: Ensure the server is running and you have configured the correct IP address in the app settings.
-   **Video not syncing**: Ensure all users have selected the exact same video file. A cryptographic hash check is performed to warn about mismatches.
-   **Firebase Errors**: Double-check your `google-services.json` and `firebase_options.dart`. ensure Email/Password auth is enabled in Firebase Console.

---

## 🤝 Contributing

Contributions are welcome! Please feel free to submit a Pull Request.

## 📄 License

This project is licensed under the MIT License.
