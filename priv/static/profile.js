// Only submit the cropped pixels, never the source file or its metadata.
function resetPreview(form) {
  form.elements.pixels.value = "";
  form.querySelector("canvas").hidden = true;
  form.querySelector("[role=alert]").hidden = true;
  form.querySelector("button[type=submit]").disabled = true;
}

document.addEventListener("close", ({ target }) => {
  if (target.id !== "profile") return;
  const form = target.querySelector('form[method="post"]');
  form.reset();
  resetPreview(form);
}, true);

document.addEventListener("change", async ({ target }) => {
  if (target.id !== "photo") return;
  const form = target.form;
  resetPreview(form);
  const file = target.files[0];
  if (!file) return;

  const error = form.querySelector("[role=alert]");
  if (file.size > 10_000_000 || !["image/jpeg", "image/png", "image/webp"].includes(file.type)) {
    error.textContent = "Choose a JPEG, PNG or WebP up to 10 MB.";
    error.hidden = false;
    return;
  }

  let bitmap;
  try {
    bitmap = await createImageBitmap(file);
    if (target.files[0] !== file) return;
    const { width, height } = bitmap;
    const side = Math.min(width, height);
    const canvas = form.querySelector("canvas");
    const ctx = canvas.getContext("2d");
    ctx.clearRect(0, 0, canvas.width, canvas.height);
    ctx.imageSmoothingQuality = "high";
    ctx.drawImage(bitmap, (width - side) / 2, (height - side) / 2, side, side,
                  0, 0, canvas.width, canvas.height);
    const pixels = ctx.getImageData(0, 0, canvas.width, canvas.height).data;
    form.elements.pixels.value = btoa(String.fromCharCode(...pixels));
    canvas.hidden = false;
    form.querySelector("button[type=submit]").disabled = false;
  } catch {
    if (target.files[0] !== file) return;
    error.textContent = "Could not read this picture. Choose another file.";
    error.hidden = false;
  } finally {
    bitmap?.close();
  }
});
