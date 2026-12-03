<div align="center">
  <img src="mobile/assets/images/app_icon_navy.png" alt="KitchenFlow application icon" width="88" />
  <h1>KitchenFlow</h1>
  <p><strong>Multi-Brand Point-of-Sale &amp; Kitchen Management System</strong></p>
  <p>One platform for counter operations, kitchen fulfillment, and restaurant management.</p>
  <p>
    <a href="#features">Features</a> ·
    <a href="#architecture">Architecture</a> ·
    <a href="#getting-started">Getting started</a> ·
    <a href="#quality-and-delivery">Quality &amp; delivery</a> ·
    <a href="#documentation">Documentation</a>
  </p>
</div>

## Overview

KitchenFlow is a multi-brand point-of-sale (POS) and kitchen management system developed by the PenguSweng team for the KKFC project. It connects counter staff, kitchen personnel, and management through an Android staff application and a browser-based management workspace, backed by a shared API and database.

The platform is designed for a shared kitchen serving **Gamcheon**, **Aurelia's Inasal**, and **King Kungs Kafe**. It brings brand-specific menus, channel-based pricing, order processing, kitchen tickets, quality control, and operational oversight into a common workflow.

## Features

| Staff application | Management web |
| --- | --- |
| Multi-brand menu browsing and order entry | Operational dashboard and kitchen overview |
| Channel-specific pricing, cart, and item modifiers | Brand, menu, and modifier management |
| Order confirmation, checkout, and payment recording | Recipe authoring, ingredients, steps, and history |
| Recent orders and authorized cancellation, void, and refund workflows | Order and payment monitoring |
| Kitchen Display System (KDS), preparation, QC, rework, and handover | Staff account administration and audit history |
| Manual menu-item availability management | Role-based access and authorized management actions |

Access depends on the user's role and server-side authorization. The application supports superadmin, recipe manager, supervisor, kitchen head, kitchen staff, and cashier staff roles. Recipe managers use the web workspace; cashiers use the staff application. Superadmins and supervisors can switch between POS and kitchen workspaces on mobile.

KitchenFlow supports manual entry of orders from delivery channels; it does not require direct integration with delivery-platform APIs. The current scope does not include automated inventory or stock deduction, production-batch management, demand forecasting, full accounting, or an account-request approval pipeline.

## Architecture

```mermaid
flowchart TD
    M["Staff application · Flutter / Android"] --> A["NestJS REST API"]
    W["Management web · Next.js"] --> A
    A --> P["Prisma · PostgreSQL"]
    A --> S["Private AWS S3 storage"]
    S -. "Optional signed delivery" .-> C["CloudFront"]
```

Both clients use the same backend for business rules, authentication, role-based authorization, order processing, and operational data. The API manages database persistence and private image assets.

### Technology stack

| Area | Technology |
| --- | --- |
| Staff application | Flutter, Dart, Riverpod, GoRouter, Dio |
| Management web | Next.js 16, React 19, TypeScript, Tailwind CSS |
| Backend | Node.js 22, NestJS 11, REST, Swagger/OpenAPI |
| Database | PostgreSQL 17, Prisma 7.8 |
| Storage | AWS S3, optional CloudFront signed URLs |
| Testing | Flutter Test, Alchemist, Jest, Supertest, Robot Framework, Vitest, Playwright |
| Delivery | GitHub Actions, Docker, Render API deployment and Vercel web configuration |

### Repository structure

```text
kitchenflow/
├── mobile/           # Flutter staff application (POS and KDS)
├── web/              # Next.js management workspace
├── server/           # NestJS API, Prisma schema and migrations
├── features/         # Feature specifications and test scenarios
├── robot/            # Robot Framework end-to-end tests
├── docs/             # Supporting technical documentation
├── .github/          # CI, APK release and automation workflows
├── docker-compose.yml
├── docker-compose.mobile-test.yml
└── README.md
```

## Getting started

### Prerequisites

- Git, Docker Desktop with Docker Compose, and Node.js 22 with npm.
- Flutter SDK (3.47.7 to match the documented CI setup), Android Studio, Java 17, Android SDK, and NDK `28.2.13676358` for Android development.
- Google Chrome for browser-based development; Python 3.12+ for Robot Framework testing.

### 1. Clone the repository

```bash
git clone https://github.com/pengusweng/kitchenflow.git
cd kitchenflow
git switch development
```

Use the approved release branch instead if reproducing a particular deployed revision.

### 2. Start the database and API

Copy the root `.env.example` to `.env`. Set a strong local `DB_PASSWORD` and retain the default local ports unless you need to change them. Make sure no existing server-level environment file points at a shared or production database.

Start PostgreSQL from the repository root:

```bash
docker compose up -d --wait db
```

In a separate terminal, from the repository root:

```bash
cd server
npm ci
npm run prisma:generate
npx prisma migrate deploy
npm run start:dev
```

For local execution, use `DB_HOST=localhost` and the same database credentials as the root `.env`. If using `DATABASE_URL`, ensure it points to this local database; it takes precedence over the individual database variables. Apply migrations only to the intended database.

For a fresh local demo database, `npm run db:seed` from `server/` creates the configured seed data. Run it separately before starting the API if you need sample accounts and menu data. See the [server guide](server/README.md) and [seed data guide](server/prisma/seed-data/README.md). Do not reuse demo credentials or run demo seeding against a live database.

The API is available at `http://localhost:3000/api`. Open [Swagger UI](http://localhost:3000/api/docs) to explore the endpoints or [the health endpoint](http://localhost:3000/api/health) to check database connectivity.

The alternative `docker compose up --build -d` runs both the database and API in containers. Apply the committed Prisma migrations to the local database first using the server CLI; the normal API Dockerfile starts the API without applying migrations automatically.

### 3. Run the management web

Copy `web/.env.example` to `web/.env` and confirm the backend origin:

```dotenv
API_URL=http://localhost:3000
```

In another terminal, from the repository root:

```bash
cd web
npm ci
npm run dev
```

Open [http://localhost:3001](http://localhost:3001). The web application expects the backend origin **without** `/api` and proxies API requests itself.

### 4. Run the staff application

Start an Android emulator. In another terminal, from the repository root:

```bash
cd mobile
flutter doctor
flutter pub get
flutter devices
flutter run -d emulator-5554 --dart-define-from-file=env/dev-emulator.json
```

Replace `emulator-5554` with the actual device ID. The checked-in emulator configuration uses `http://10.0.2.2:3000/api` to reach the host API. For browser development instead:

```bash
flutter run -d chrome --dart-define-from-file=env/dev-chrome.json
```

The mobile API URL must include `/api`. On a physical Android device, localhost and `10.0.2.2` are not substitutes for an accessible backend; configure an approved reachable API endpoint. See [mobile setup](mobile/README.md) and [Android builds and updates](mobile/UPDATES.md).

### Local services

| Service | Default address |
| --- | --- |
| Management web | `http://localhost:3001` |
| API | `http://localhost:3000/api` |
| API documentation | `http://localhost:3000/api/docs` |
| PostgreSQL | `localhost:5432` |

Run `docker compose down` from the repository root to stop the local containers. The `postgres_data` volume persists. **Do not use `docker compose down -v` unless you intentionally want to delete the local database volume.**

## Quality and delivery

### Local quality checks

Run these from the corresponding application directories before submitting changes:

| Component | Commands |
| --- | --- |
| Mobile | `flutter analyze`, `flutter test` |
| Web | `npm run lint`, `npm run typecheck`, `npm test`, `npm run build` |
| Backend | `npm run lint:check`, `npm run format:check`, `npm run test:unit`, `npm run build` |

Integration and end-to-end tests require the isolated test database, migrated schema, prepared fixtures, and—in the mobile device suites—an emulator. Follow [TESTING.md](TESTING.md) and [web/TESTING.md](web/TESTING.md) for the complete setup and test reports. Never run test fixture preparation against a shared or production database.

GitHub Actions selects the relevant backend, Flutter, and web CI pipelines based on changed files, reports failures, and aggregates the final CI result. Android release automation builds signed APKs for qualifying changes, with an optional update feed configured through repository variables.

### Branch and release workflow

```mermaid
flowchart LR
    F["Feature / fix branch"] -->|"Reviewed PR"| D[development]
    D -->|"Promotion PR"| S[staging]
    S -->|"Acceptance + promotion PR"| P[main]
```

The documented promotion branches are `development`, `staging`, and `main`. Review pull requests, check applicable CI results, validate the deployed build, and promote accepted changes according to [STAGING.md](STAGING.md).

These branches are promotion stages, not proof of separate hosted environments. The documented configuration uses a shared API URL and database; switching the deployed Render branch changes the backend used by connected clients. A merge to `main` alone does not necessarily deploy production. The release guide describes the required hosting, migration, and update-feed checks.

- [GitHub Actions](https://github.com/pengusweng/kitchenflow/actions) — workflow runs and build artifacts.
- [GitHub Releases](https://github.com/pengusweng/kitchenflow/releases) — APK downloads when published.

## Configuration and security

- Use `.env.example`, `server/.env.example`, and `web/.env.example` as configuration references. Never commit real credentials, session tokens, signing keys, or database URLs containing passwords.
- Keep PostgreSQL private and use HTTPS for hosted API traffic. Apply reviewed Prisma migrations as part of deployment; avoid automatic schema pushes against production.
- Protected API endpoints enforce role permissions; sensitive operations use additional action-PIN checks where required. See [PIN protection](server/docs/pin-guard/README.md) and [recipe access](server/docs/recipe-access.md).
- Configure private S3 storage for image assets. Persist object keys, not temporary signed URLs. Use least-privilege storage permissions and authorized access.

<details>
<summary>Private image storage and optional CloudFront configuration</summary>

Create a private S3 bucket (default region `ap-southeast-1`) with Block Public Access, encryption, and versioning. Grant the backend only the required object permissions for the intended bucket and `uploads/*` prefix. Configure `AWS_REGION` and `S3_BUCKET` in the backend runtime environment. Use an authorized AWS profile for local development or an appropriate runtime role; never commit credentials.

The asset endpoint accepts authenticated JPG/PNG multipart uploads, validates type and decoded content, and returns a generated object key and short-lived download URL. The existing asset guide documents a 5 MiB and 20 megapixel limit. Use Swagger for the current request and response contract. `GET /api/assets/download-url` refreshes a signed URL after checking ownership and existence.

Without `S3_PUBLIC_BASE_URL`, the service uses S3 signed download URLs. To use CloudFront, configure Origin Access Control, a trusted key group for signed viewer access, and an HTTPS distribution origin (no path or query). Supply `S3_PUBLIC_BASE_URL`, `CLOUDFRONT_KEY_PAIR_ID`, and either `CLOUDFRONT_PRIVATE_KEY_FILE` or `CLOUDFRONT_PRIVATE_KEY` securely to the backend. The key ID identifies the CloudFront public key, not the distribution. Keep PEM files outside Git and mount them read-only if used in a container. Invalid CloudFront signing configuration must not be treated as permission to serve private assets publicly.

Verify that a signed URL works and unsigned access is denied. For the previous detailed configuration procedure, see the [storage section of the prior README](https://github.com/pengusweng/kitchenflow/blob/40ac10158680b38cd8d96a97fbec12c1fc3431a3/README.md#private-file-storage-on-aws-s3).

</details>

## Documentation

| Guide | Purpose |
| --- | --- |
| [Mobile](mobile/README.md) | Flutter setup and device tests |
| [Management web](web/README.md) | Web configuration and development |
| [Backend](server/README.md) | API setup and database operations |
| [Database schema](server/prisma/schema.prisma) · [ERD](server/docs/erd.dbml) | Data model and relationships |
| [Orders API](server/docs/orders-api.md) · [Audit API](server/docs/audit-api.md) | API contracts and audit records |
| [Testing](TESTING.md) · [Web testing](web/TESTING.md) | Test setup, scenarios, and reporting |
| [Staging and deployment](STAGING.md) | Release promotion and hosting configuration |
| [Android updates](mobile/UPDATES.md) | Signed APK builds, installation, and update feed |
| [CI failure reporting](.github/CI_FAILURE_ISSUES.md) | Automated failure issue handling |

## Project team

Developed by **PenguSweng — STSWENG Group 02** as a software engineering project. Use [GitHub Issues](https://github.com/pengusweng/kitchenflow/issues) for defects and change requests and [the project board](https://github.com/orgs/pengusweng/projects/1) for work tracking. Contribute through reviewed pull requests targeting `development`.
