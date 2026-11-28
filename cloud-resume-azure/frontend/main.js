// Visitor counter. API_URL is filled in Phase 3, once the Function App is live.
const API_URL = "";

async function updateVisitorCount() {
  const el = document.getElementById("visitor-count");
  if (!el || !API_URL) return;

  try {
    const res = await fetch(API_URL, { method: "POST" });
    if (!res.ok) throw new Error(`HTTP ${res.status}`);
    const data = await res.json();
    el.textContent = Number(data.count).toLocaleString("en-US");
  } catch (err) {
    console.error("Visitor counter failed:", err);
    el.textContent = "—";
  }
}

updateVisitorCount();
