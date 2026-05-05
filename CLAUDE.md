# testapp

## Tech Stack
- Backend: Spring Boot 3.x + Java 21 + PostgreSQL 16
- Frontend: Flutter 3.x with Riverpod state management
- Build: Gradle (backend), Flutter CLI (frontend)
- Containerization: Docker + Docker Compose

## Build & Test Commands
- Backend build: `./gradlew build`
- Backend tests: `./gradlew test`
- Backend run: `./gradlew bootRun`
- Frontend run: `flutter run`
- Frontend tests: `flutter test`
- Lint: `./gradlew checkstyleMain` / `flutter analyze`
- Docker: `docker-compose up -d`

## Architecture
- Backend follows Clean Architecture: domain → application → infrastructure
- API endpoints: `src/main/java/com/testapp/api/`
- DTOs in `*.dto` packages — never expose entities directly
- Use MapStruct for entity ↔ DTO mapping
- Flutter follows feature-first folder structure under `lib/`

## Code Standards
- Java: 4-space indentation, explicit types (no `var`), SLF4J for logging
- Dart: 2-space indentation, prefer `final` for locals
- Every public method needs Javadoc / dartdoc
- Never hardcode secrets — use environment variables
- All REST controllers must have integration tests

## Infrastructure & Deployment
- Terraform in `infra/` — AWS ECS (backend) + S3/CloudFront (Flutter web)
- Local deploy: `cd infra && python deploy.py backend` / `python deploy.py frontend`
- CI/CD: `.github/workflows/` — auto-deploys on merge to main via GitHub OIDC (no static AWS keys)
- First-time setup: `python deploy.py infra` then `python deploy.py ci-setup`

## Git Workflow
- Branch: `feature/TICKET-123-short-description`
- Commits: conventional commits (`feat(module): description`)
- Always rebase on main before PR
