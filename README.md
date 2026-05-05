# testapp

## Prerequisites
- Java 21+
- Flutter 3.22+
- Docker & Docker Compose
- PostgreSQL 16 (or use Docker)

## Getting Started

### Backend
```bash
cd backend
docker-compose up -d          # Start PostgreSQL & Redis
./gradlew bootRun             # Start Spring Boot
```

### Frontend
```bash
cd frontend
flutter pub get
flutter run
```

## Project Structure
```
testapp/
├── backend/          # Spring Boot API
│   └── src/main/java/com/testapp/
│       ├── features/       # Feature modules
│       ├── common/         # Shared utilities
│       └── config/         # Configuration
├── frontend/         # Flutter app
│   └── lib/
│       ├── features/       # Feature modules
│       ├── core/           # Core utilities
│       └── shared/         # Shared widgets/models
└── .claude/          # Claude Code configuration
```
