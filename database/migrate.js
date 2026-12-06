const fs = require("node:fs");
const path = require("node:path");
const mysql = require("../backend/node_modules/mysql2/promise");

const migrationFiles = [
  "smartticket_schema_v1.sql",
  "migrations/001_phase2_teams.sql",
  "migrations/002_phase3_invitations.sql",
  "migrations/003_ticket_team.sql",
  "migrations/004_password_reset.sql",
  "migrations/005_client_invitations.sql",
  "migrations/006_user_location.sql",
  "migrations/007_client_invitations_pending_unique.sql",
  "migrations/008_pmo_succession_mail_settings.sql",
];

async function main() {
  const required = ["DB_HOST", "DB_USERNAME", "DB_PASSWORD", "DB_NAME"];
  for (const name of required) {
    if (!process.env[name]) {
      throw new Error(`Missing required environment variable: ${name}`);
    }
  }

  const connection = await mysql.createConnection({
    host: process.env.DB_HOST,
    port: Number(process.env.DB_PORT || 3306),
    user: process.env.DB_USERNAME,
    password: process.env.DB_PASSWORD,
    database: process.env.DB_NAME,
    multipleStatements: true,
    connectTimeout: 10000,
  });

  try {
    for (const relativePath of migrationFiles) {
      const filePath = path.join(__dirname, relativePath);
      console.log(`Applying ${relativePath}`);
      await connection.query(fs.readFileSync(filePath, "utf8"));
    }
    console.log("SmartTicket schema and migrations applied");
  } finally {
    await connection.end();
  }
}

main().catch((error) => {
  console.error(`Database initialization failed: ${error.code || error.name}`);
  process.exitCode = 1;
});
