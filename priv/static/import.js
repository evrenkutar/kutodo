// Keep notes, attachments, account metadata and Microsoft IDs out of the request.
const importFields = ["lists", "displayName", "tasks", "title", "status", "importance",
  "checklistItems", "isChecked"];

function clearImport(form) {
  form.elements.export_data.value = "";
  form.querySelector("[role=alert]").hidden = true;
  form.querySelector("[aria-live]").textContent = "";
  form.querySelector("button[type=submit]").disabled = true;
}

document.addEventListener("close", ({target}) => {
  if (target.id !== "import-lists") return;
  const form = target.querySelector("form");
  form.reset();
  clearImport(form);
}, true);

document.addEventListener("change", async ({target}) => {
  if (target.id !== "exports") return;
  const form = target.form;
  clearImport(form);
  const selection = target.files;
  const files = Array.from(selection);
  if (!files.length) return;

  const error = form.querySelector("[role=alert]");
  if (files.length > 50 || files.reduce((sum, file) => sum + file.size, 0) > 20_000_000) {
    error.textContent = "Choose up to 50 JSON files, 20 MB total.";
    error.hidden = false;
    return;
  }

  const lists = [];
  for (const file of files) {
    try {
      const data = JSON.parse(await file.text());
      if (target.files !== selection) return;
      if (!Array.isArray(data.lists) || data.lists.length !== 1 ||
          typeof data.lists[0]?.displayName !== "string" || !Array.isArray(data.lists[0].tasks)) {
        throw new Error("Expected one list");
      }
      lists.push(data.lists[0]);
    } catch {
      if (target.files !== selection) return;
      error.textContent = `Could not read ${file.name}. Choose one Microsoft To Do list per JSON file.`;
      error.hidden = false;
      return;
    }
  }

  const payload = JSON.stringify({lists}, importFields);
  if (new Blob([payload]).size > 5_000_000 || new Blob([JSON.stringify(payload)]).size > 7_900_000) {
    error.textContent = "Too much task data. Choose fewer files and import the rest separately.";
    error.hidden = false;
    return;
  }
  form.elements.export_data.value = payload;
  form.querySelector("[aria-live]").textContent = lists.map(list => list.displayName).join(" · ");
  form.querySelector("button[type=submit]").disabled = false;
});
