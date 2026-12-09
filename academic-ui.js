
import {
  getAcademicYears,
  createAcademicYear,
  updateAcademicYear,
  updateAcademicYearStatus,
  getAcademicTerms,
  createAcademicTerm,
  updateAcademicTerm,
  updateAcademicTermStatus
} from "./academic-management.js";

function escapeHtml(value = "") {
  return String(value).replace(/[&<>"']/g, character => ({
    "&": "&amp;",
    "<": "&lt;",
    ">": "&gt;",
    '"': "&quot;",
    "'": "&#39;"
  })[character]);
}

function displayDate(date) {
  if (!date) return "Not set";

  return new Date(date + "T00:00:00").toLocaleDateString(
    "en-UG",
    {
      day: "numeric",
      month: "short",
      year: "numeric"
    }
  );
}

function statusOptions(status, type) {
  const statuses = type === "year"
    ? ["planned", "active", "completed"]
    : ["upcoming", "active", "completed"];

  return statuses.map(item => `
    <option value="${item}" ${item === status ? "selected" : ""}>
      ${item.charAt(0).toUpperCase() + item.slice(1)}
    </option>
  `).join("");
}

function renderTerm(term) {
  return `
    <div class="academic-term">
      <div class="academic-term-info">
        <strong>${escapeHtml(term.name)}</strong>
        <span>Term ${term.term_number}</span>
        <small>
          ${displayDate(term.start_date)}
          – ${displayDate(term.end_date)}
        </small>
      </div>

      <div class="academic-term-actions">
        <span class="academic-status">${escapeHtml(term.status)}</span>

        <button
          type="button"
          class="btn btn-secondary"
          data-action="edit-term"
          data-id="${escapeHtml(term.id)}"
        >
          Edit
        </button>

        <select
          class="input academic-status-select"
          data-action="term-status"
          data-id="${escapeHtml(term.id)}"
          aria-label="Change term status"
        >
          ${statusOptions(term.status, "term")}
        </select>
      </div>

      <form
        class="academic-edit-form"
        data-form="edit-term"
        data-id="${escapeHtml(term.id)}"
        hidden
      >
        <div class="form-group">
          <label class="label">Term name</label>
          <input
            class="input"
            name="name"
            value="${escapeHtml(term.name)}"
            required
          >
        </div>

        <div class="form-group">
          <label class="label">Term number</label>
          <input
            class="input"
            type="number"
            name="termNumber"
            min="1"
            step="1"
            value="${term.term_number}"
            required
          >
        </div>

        <div class="form-group">
          <label class="label">Start date</label>
          <input
            class="input"
            type="date"
            name="startDate"
            value="${escapeHtml(term.start_date)}"
            required
          >
        </div>

        <div class="form-group">
          <label class="label">End date</label>
          <input
            class="input"
            type="date"
            name="endDate"
            value="${escapeHtml(term.end_date)}"
            required
          >
        </div>

        <button class="btn btn-primary" type="submit">
          Save changes
        </button>

        <button
          class="btn btn-secondary"
          type="button"
          data-action="cancel-edit"
        >
          Cancel
        </button>
      </form>
    </div>
  `;
}

function renderYear(year, terms) {
  return `
    <section class="card academic-year-card">
      <div class="academic-year-header">
        <div>
          <h3>${escapeHtml(year.name)}</h3>
          <p class="text-muted">
            ${displayDate(year.start_date)}
            – ${displayDate(year.end_date)}
          </p>
        </div>

        <span class="academic-status">
          ${escapeHtml(year.status)}
        </span>
      </div>

      <div class="academic-year-actions">
        <button
          type="button"
          class="btn btn-secondary"
          data-action="edit-year"
          data-id="${escapeHtml(year.id)}"
        >
          Edit year
        </button>

        <select
          class="input academic-status-select"
          data-action="year-status"
          data-id="${escapeHtml(year.id)}"
          aria-label="Change academic year status"
        >
          ${statusOptions(year.status, "year")}
        </select>
      </div>

      <form
        class="academic-edit-form"
        data-form="edit-year"
        data-id="${escapeHtml(year.id)}"
        hidden
      >
        <div class="form-group">
          <label class="label">Academic year name</label>
          <input
            class="input"
            name="name"
            value="${escapeHtml(year.name)}"
            required
          >
        </div>

        <div class="form-group">
          <label class="label">Start date</label>
          <input
            class="input"
            type="date"
            name="startDate"
            value="${escapeHtml(year.start_date)}"
            required
          >
        </div>

        <div class="form-group">
          <label class="label">End date</label>
          <input
            class="input"
            type="date"
            name="endDate"
            value="${escapeHtml(year.end_date)}"
            required
          >
        </div>

        <button class="btn btn-primary" type="submit">
          Save changes
        </button>

        <button
          class="btn btn-secondary"
          type="button"
          data-action="cancel-edit"
        >
          Cancel
        </button>
      </form>

      <div class="academic-terms-section">
        <h4>Academic terms</h4>

        ${
          terms.length
            ? terms.map(renderTerm).join("")
            : '<p class="text-muted">No terms have been added yet.</p>'
        }

        <button
          type="button"
          class="btn btn-secondary"
          data-action="toggle-term-form"
          data-id="${escapeHtml(year.id)}"
        >
          + Add term
        </button>

        <form
          class="academic-add-term-form"
          data-form="add-term"
          data-id="${escapeHtml(year.id)}"
          hidden
        >
          <div class="form-group">
            <label class="label">Term name</label>
            <input
              class="input"
              name="name"
              placeholder="e.g. Term 1"
              required
            >
          </div>

          <div class="form-group">
            <label class="label">Term number</label>
            <input
              class="input"
              name="termNumber"
              type="number"
              min="1"
              step="1"
              placeholder="1"
              required
            >
          </div>

          <div class="form-group">
            <label class="label">Start date</label>
            <input
              class="input"
              name="startDate"
              type="date"
              required
            >
          </div>

          <div class="form-group">
            <label class="label">End date</label>
            <input
              class="input"
              name="endDate"
              type="date"
              required
            >
          </div>

          <button class="btn btn-primary" type="submit">
            Save term
          </button>

          <button
            class="btn btn-secondary"
            type="button"
            data-action="cancel-edit"
          >
            Cancel
          </button>
        </form>
      </div>
    </section>
  `;
}

export async function renderAcademicManagement(
  container,
  schoolId,
  onBack = () => {}
) {
  if (!container || !schoolId) {
    throw new Error("A container and school ID are required.");
  }

  container.innerHTML = `
    <div class="container academic-management">
      <button
        type="button"
        class="btn btn-secondary"
        data-action="back"
      >
        ← Back to workspace
      </button>

      <div class="section-title">
        <h2>Academic management</h2>
        <p class="text-muted">
          Manage your school's academic years and terms.
        </p>
      </div>

      <div
        class="academic-message"
        role="status"
        aria-live="polite"
      ></div>

      <section class="card academic-create-year">
        <h3>Create academic year</h3>

        <form data-form="add-year">
          <div class="form-group">
            <label class="label">Academic year name</label>
            <input
              class="input"
              name="name"
              placeholder="e.g. 2027"
              required
            >
          </div>

          <div class="form-group">
            <label class="label">Start date</label>
            <input
              class="input"
              name="startDate"
              type="date"
              required
            >
          </div>

          <div class="form-group">
            <label class="label">End date</label>
            <input
              class="input"
              name="endDate"
              type="date"
              required
            >
          </div>

          <button class="btn btn-primary" type="submit">
            Create academic year
          </button>
        </form>
      </section>

      <div class="academic-years-list">
        <p class="text-muted">Loading academic years...</p>
      </div>
    </div>
  `;

  const message = container.querySelector(".academic-message");
  const yearsList = container.querySelector(".academic-years-list");

  function showMessage(text, type = "success") {
    message.textContent = text;
    message.className = `academic-message ${type}`;
  }

  async function loadYears() {
    yearsList.innerHTML =
      '<p class="text-muted">Loading academic years...</p>';

    try {
      const years = await getAcademicYears(schoolId);

      const termGroups = await Promise.all(
        years.map(year => getAcademicTerms(year.id))
      );

      yearsList.innerHTML = years.length
        ? years.map((year, index) =>
            renderYear(year, termGroups[index])
          ).join("")
        : '<div class="card"><p>No academic years created yet.</p></div>';

    } catch (error) {
      yearsList.innerHTML = `
        <div class="card">
          <p>Unable to load academic years.</p>
          <button
            type="button"
            class="btn btn-secondary"
            data-action="reload"
          >
            Try again
          </button>
        </div>
      `;

      showMessage(error.message, "error");
    }
  }

  container.onclick = async event => {
    const button = event.target.closest("[data-action]");

    if (!button) return;

    const action = button.dataset.action;
    const id = button.dataset.id;

    if (action === "back") {
      onBack();
      return;
    }

    if (action === "reload") {
      await loadYears();
      return;
    }

    if (action === "toggle-term-form") {
      const form = container.querySelector(
        `[data-form="add-term"][data-id="${id}"]`
      );

      if (form) form.hidden = !form.hidden;
      return;
    }

    if (action === "edit-year" || action === "edit-term") {
      const type = action === "edit-year" ? "edit-year" : "edit-term";

      const form = container.querySelector(
        `[data-form="${type}"][data-id="${id}"]`
      );

      if (form) form.hidden = !form.hidden;
      return;
    }

    if (action === "cancel-edit") {
      const form = button.closest("form");
      if (form) form.hidden = true;
    }
  };

  container.onchange = async event => {
    const select = event.target.closest("[data-action]");

    if (!select) return;

    const { action, id } = select.dataset;
    const status = select.value;

    try {
      if (action === "year-status") {
        await updateAcademicYearStatus(id, status);
        showMessage("Academic year status updated.");
      } else if (action === "term-status") {
        await updateAcademicTermStatus(id, status);
        showMessage("Academic term status updated.");
      } else {
        return;
      }

      await loadYears();

    } catch (error) {
      showMessage(error.message, "error");
      await loadYears();
    }
  };

  container.onsubmit = async event => {
    const form = event.target.closest("form[data-form]");

    if (!form) return;

    event.preventDefault();

    const formData = new FormData(form);
    const values = Object.fromEntries(formData.entries());

    const type = form.dataset.form;
    const id = form.dataset.id;

    const submitButton = form.querySelector(
      'button[type="submit"]'
    );

    if (submitButton) {
      submitButton.disabled = true;
      submitButton.textContent = "Saving...";
    }

    try {
      if (type === "add-year") {
        await createAcademicYear({
          schoolId,
          name: values.name,
          startDate: values.startDate,
          endDate: values.endDate
        });

        showMessage("Academic year created successfully.");

      } else if (type === "edit-year") {
        await updateAcademicYear(id, {
          name: values.name,
          startDate: values.startDate,
          endDate: values.endDate
        });

        showMessage("Academic year updated successfully.");

      } else if (type === "add-term") {
        await createAcademicTerm({
          schoolId,
          academicYearId: id,
          name: values.name,
          termNumber: values.termNumber,
          startDate: values.startDate,
          endDate: values.endDate
        });

        showMessage("Academic term created successfully.");

      } else if (type === "edit-term") {
        await updateAcademicTerm(id, {
          name: values.name,
          termNumber: values.termNumber,
          startDate: values.startDate,
          endDate: values.endDate
        });

        showMessage("Academic term updated successfully.");
      }

      form.reset();
      await loadYears();

    } catch (error) {
      showMessage(error.message, "error");

      if (submitButton) {
        submitButton.disabled = false;
        submitButton.textContent = "Save";
      }
    }
  };

  await loadYears();
}
