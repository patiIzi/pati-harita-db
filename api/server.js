const express = require("express");
const sql = require("mssql");
const cors = require("cors");
require("dotenv").config();

const app = express();
const PORT = process.env.PORT || 3000;
const dbConfig = {
  server: process.env.DB_SERVER,
  database: process.env.DB_DATABASE,
  user: process.env.DB_USER,
  password: process.env.DB_PASSWORD,
  options: {
    instanceName: process.env.DB_INSTANCE,
    encrypt: false,
    trustServerCertificate: true
  }
};
 

app.use(cors());
app.use(express.json());

app.get("/", (req, res) => {
  res.json({ message: "Pati İzi API çalışıyor." });
});

app.get("/health", async (req, res) => {
  try {
    const pool = await sql.connect(dbConfig);

    await pool.request().query("SELECT 1 AS connected");

    res.json({
      status: "ok",
      database: "connected"
    });
  } catch (error) {
    res.status(500).json({
      status: "error",
      database: "disconnected",
      message: error.message
    });
  }
});

app.listen(PORT, () => {
  console.log(`Pati İzi API http://localhost:${PORT} adresinde çalışıyor.`);
});
