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
app.get("/posts", async (req, res) => {
  try {
    const pool = await sql.connect(dbConfig);

    const result = await pool.request().query(`
      SELECT
        p.id AS post_id,
        p.title,
        p.body,
        p.post_type,
        u.full_name AS author_name,
        p.created_at
      FROM dbo.posts AS p
      INNER JOIN dbo.users AS u ON u.id = p.user_id
      WHERE p.is_deleted = 0
      ORDER BY p.created_at DESC
    `);

    res.json(result.recordset);
  } catch (error) {
    res.status(500).json({
      error: "Gönderiler alınamadı.",
      message: error.message
    });
  }
});

app.get("/providers/top-rated", async (req, res) => {
  try {
    const pool = await sql.connect(dbConfig);

    const result = await pool.request().query(`
      SELECT
        provider_id,
        business_name,
        avg_rating,
        review_count,
        rating_rank
      FROM dbo.vw_top_rated
      ORDER BY rating_rank ASC
    `);

    res.json(result.recordset);
  } catch (error) {
    res.status(500).json({
      error: "Sağlayıcılar alınamadı.",
      message: error.message
    });
  }
});

app.post("/reviews", async (req, res) => {
  try {
    const { booking_id, reviewer_id, rating, comment } = req.body;

    const pool = await sql.connect(dbConfig);

    const result = await pool.request()
      .input("booking_id", sql.Int, booking_id)
      .input("reviewer_id", sql.Int, reviewer_id)
      .input("rating", sql.Int, rating)
      .input("comment", sql.NVarChar(1000), comment || null)
      .execute("dbo.sp_add_review");

    res.status(201).json(result.recordset);
  } catch (error) {
    res.status(400).json({
      error: "Değerlendirme eklenemedi.",
      message: error.message
    });
  }
});

app.get("/places", async (req, res) => {
  try {
    const pool = await sql.connect(dbConfig);
    const result = await pool.request().query(`
      SELECT p.id, p.business_name AS name,
             CASE WHEN p.provider_type = N'sitter' THEN 'caregiver' ELSE 'clinic' END AS type,
             d.name AS district, a.location.Lat AS lat, a.location.Long AS lng,
             p.avg_rating AS rating, p.review_count AS reviews
      FROM dbo.providers AS p
      INNER JOIN dbo.addresses AS a ON a.id = p.address_id
      INNER JOIN dbo.districts AS d ON d.id = a.district_id
      WHERE p.is_deleted = 0
    `);
    res.json(result.recordset);
  } catch (error) {
    res.status(500).json({ error: "Yerler alınamadı.", message: error.message });
  }
});

app.post("/posts", async (req, res) => {
  const { user_id, title, body } = req.body;
  if (!Number.isInteger(user_id) || !title || !body) {
    return res.status(400).json({ error: "user_id, title ve body zorunludur." });
  }
  try {
    const pool = await sql.connect(dbConfig);
    const result = await pool.request()
      .input("user_id", sql.Int, user_id)
      .input("title", sql.NVarChar(150), title)
      .input("body", sql.NVarChar(sql.MAX), body)
      .query(`INSERT INTO dbo.posts (user_id, title, body)
              VALUES (@user_id, @title, @body);
              SELECT SCOPE_IDENTITY() AS id;`);
    res.status(201).json({ created: result.recordset[0].id });
  } catch (error) {
    res.status(500).json({ error: "Gönderi eklenemedi.", message: error.message });
  }
});

app.delete("/posts/:id", async (req, res) => {
  const id = Number(req.params.id);
  if (!Number.isInteger(id)) {
    return res.status(400).json({ error: "Geçersiz id." });
  }
  try {
    const pool = await sql.connect(dbConfig);
    const result = await pool.request()
      .input("id", sql.Int, id)
      .query(`UPDATE dbo.posts SET is_deleted = 1, updated_at = SYSDATETIME()
              WHERE id = @id AND is_deleted = 0`);
    if (!result.rowsAffected[0]) return res.status(404).json({ error: "Gönderi bulunamadı." });
    res.json({ deleted: id });
  } catch (error) {
    res.status(500).json({ error: "Gönderi silinemedi.", message: error.message });
  }
});

app.put("/posts/:id", async (req, res) => {
  const id = Number(req.params.id);
  const { title, body } = req.body;
  if (!Number.isInteger(id) || !title || !body) {
    return res.status(400).json({ error: "id, title ve body zorunludur." });
  }
  try {
    const pool = await sql.connect(dbConfig);
    const result = await pool.request()
      .input("id", sql.Int, id)
      .input("title", sql.NVarChar(150), title)
      .input("body", sql.NVarChar(sql.MAX), body)
      .query(`UPDATE dbo.posts SET title = @title, body = @body, updated_at = SYSDATETIME()
              WHERE id = @id AND is_deleted = 0`);
    if (!result.rowsAffected[0]) return res.status(404).json({ error: "Gönderi bulunamadı." });
    res.json({ updated: id });
  } catch (error) {
    res.status(500).json({ error: "Gönderi güncellenemedi.", message: error.message });
  }
});

app.listen(PORT, () => {
  console.log(`Pati İzi API http://localhost:${PORT} adresinde çalışıyor.`);
});
