const boxes = document.querySelectorAll(".box");
const detailName = document.getElementById("detail-name");
const detailText = document.getElementById("detail-text");

boxes.forEach((box) => {
  box.addEventListener("click", () => {
    boxes.forEach((other) => other.setAttribute("aria-pressed", String(other === box)));
    detailName.textContent = box.textContent;
    detailText.textContent = box.dataset.text;
  });
});

// ถาม server จริงทุกครั้งที่เปิดหน้า
const status = document.getElementById("status");
const started = performance.now();
fetch(status.dataset.url, { cache: "no-store" })
  .then((response) => {
    if (!response.ok) throw new Error(response.status);
    const ms = Math.round(performance.now() - started);
    status.textContent = `ตอนนี้เว็บและฐานข้อมูลทำงานปกติ server ตอบกลับใน ${ms} มิลลิวินาที`;
  })
  .catch(() => {
    status.textContent = "ตอนนี้ติดต่อ server ไม่ได้ ลองโหลดหน้าใหม่อีกครั้ง";
  });
