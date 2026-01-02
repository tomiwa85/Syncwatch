# SyncWatch

SyncWatch is a cross-platform application (Windows & Android) that allows you to watch movies with friends in real-time. It features synchronized video playback, room management, and integrated voice/video calling capabilities.

## Features

-   **Synchronized Playback**: Watch local video files in perfect sync with others in the room. Play, pause, and seek actions are mirrored across all connected clients.
-   **Room System**: Create private rooms or join existing ones using a unique Room ID.
-   **Real-time Communication**:
    -   **Chat**: Text chat with persistence.
    -   **Voice & Video Calls**: Built-in WebRTC support for seamless communication during playback.
-   **Cross-Platform**: Optimized for Windows (Desktop) and Android.
-   **Authentication**: Secure user sign-up and sign-in powered by Firebase.

## Tech Stack

### Client (Flutter)
-   **Framework**: Flutter
-   **State Management**: Provider
-   **Video Player**: `media_kit` (mpv-based)
-   **Real-time**: `socket_io_client`, `flutter_webrtc`
-   **Backend Services**: Firebase (Auth, Firestore)

### Server (Node.js)
-   **Runtime**: Node.js
-   **Framework**: Express
-   **Real-time**: Socket.io

## Getting Started

### Prerequisites
-   [Flutter SDK](https://flutter.dev/docs/get-started/install) installed.
-   [Node.js](https://nodejs.org/) installed.
-   A Firebase project set up for Authentication and Firestore.

### Server Setup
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
    (For development with auto-restart: `npm run dev`)

### Client Setup
1.  Navigate to the client directory:
    ```bash
    cd client
    ```
2.  Install dependencies:
    ```bash
    flutter pub get
    ```
3.  **Firebase Configuration**:
    -   Ensure you have configured your Firebase project.
    -   For Android: Place `google-services.json` in `client/android/app/`.
    -   For Windows: Ensure correct Firebase configuration in your Dart code (e.g., `firebase_options.dart`).

4.  Run the application:
    ```bash
    flutter run
    ```
    -   To run on Windows specifically: `flutter run -d windows`
    -   To run on Android: `flutter run -d <device_id>`

## Contributing
Pull requests are welcome. For major changes, please open an issue first to discuss what you would like to change.

## License
[MIT](https://choosealicense.com/licenses/mit/)
