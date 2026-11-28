// Visitor counter: POSTs to the Azure Function, which increments the count in Cosmos DB.
const API_URL = "https://func-crc-furkan.azurewebsites.net/api/visitors";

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
