
import {
  getReportCards,
  getReportCard,
  createReportCard,
  updateReportCard,
  publishReportCard,
  reviewReportCard,
  unpublishReportCard
} from "./reports.js";

function escapeHTML(value = "") {
  return String(value).replace(/[&<>"']/g, char => ({
    "&": "&amp;",
    "<": "&lt;",
    ">": "&gt;",
    '"': "&quot;",
    "'": "&#039;"
  })[char]);
}

function formatDate(value) {
  if (!value) return "Not available";

  const date = new Date(value);

  if (Number.isNaN(date.getTime())) {
    return "Not available";
  }

  return date.toLocaleDateString();
}

function statusBadge(status) {
  const labels = {
    draft: "Draft",
    reviewed: "Reviewed",
    published: "Published"
  };

  return `
    <span class="report-status report-status-${escapeHTML(status)}">
      ${labels[status] || escapeHTML(status)}
    </span>
  `;
}

function showMessage(container, message, type = "info") {
  const element = container.querySelector("#report-message");

  if (!element) return;

  element.className = `report-message report-message-${type}`;
  element.textContent = message;
}

export async function renderReports(
  container,
  schoolId,
  onBack = () => {}
) {
  if (!container || !schoolId) {
    throw new Error("Reports screen requires a school.");
  }

  container.innerHTML = `
    <main class="reports-page">
      <header class="reports-header">
        <div>
          <button type="button" class="btn btn-secondary" id="reports-back">
            ← Back
          </button>
          <h1>School Reports</h1>
          <p>Manage student report cards and academic results.</p>
        </div>
        <button class="btn btn-primary" id="report-refresh">
          Refresh
        </button>
      </header>

      <div id="report-message" class="report-message" role="status"></div>

      <section class="report-card">
        <h2>Create report card</h2>

        <form id="report-create-form" class="report-form">
          <label>
            Report title
            <input name="report_title" required maxlength="150"
              placeholder="Example: P7 Term 1 Report">
          </label>

          <label>
            Student ID
            <input name="student_id" required>
          </label>

          <label>
            Class ID
            <input name="class_id" required>
          </label>

          <label>
            Academic year ID
            <input name="academic_year_id" required>
          </label>

          <label>
            Academic term ID
            <input name="term_id" required>
          </label>

          <label>
            Grading profile ID (optional)
            <input name="grading_profile_id">
          </label>

          <button class="btn btn-primary" type="submit">
            Create draft report
          </button>
        </form>
      </section>

      <section class="report-section">
        <h2>Report cards</h2>
        <div id="report-list">
          <p>Loading reports...</p>
        </div>
      </section>
    </main>
  `;

  const backButton = container.querySelector("#reports-back");
  const refreshButton = container.querySelector("#report-refresh");
  const createForm = container.querySelector("#report-create-form");
  const reportList = container.querySelector("#report-list");

  backButton.addEventListener("click", onBack);

  async function loadReports() {
    reportList.innerHTML = "<p>Loading reports...</p>";

    try {
      const reports = await getReportCards({ schoolId });

      if (!reports.length) {
        reportList.innerHTML = `
          <div class="report-empty">
            <h3>No reports yet</h3>
            <p>Create your first student report card above.</p>
          </div>
        `;
        return;
      }

      reportList.innerHTML = reports.map(report => `
        <article class="report-item">
          <div>
            <h3>${escapeHTML(report.report_title)}</h3>
            <p>Created: ${formatDate(report.created_at)}</p>
            ${statusBadge(report.status)}
          </div>

          <div class="report-actions">
            <button class="btn btn-secondary"
              data-report-action="view"
              data-report-id="${escapeHTML(report.id)}">
              View
            </button>

            ${
              report.status === "draft"
                ? `
                  <button class="btn btn-secondary"
                    data-report-action="review"
                    data-report-id="${escapeHTML(report.id)}">
                    Mark reviewed
                  </button>
                `
                : ""
            }

            ${
              report.status === "reviewed"
                ? `
                  <button class="btn btn-primary"
                    data-report-action="publish"
                    data-report-id="${escapeHTML(report.id)}">
                    Publish
                  </button>
                `
                : ""
            }

            ${
              report.status === "published"
                ? `
                  <button class="btn btn-secondary"
                    data-report-action="unpublish"
                    data-report-id="${escapeHTML(report.id)}">
                    Unpublish
                  </button>
                `
                : ""
            }
          </div>
        </article>
      `).join("");
    } catch (error) {
      reportList.innerHTML = `
        <div class="report-empty">
          <p>${escapeHTML(error.message || "Could not load reports.")}</p>
          <button class="btn btn-secondary" id="report-retry">
            Try again
          </button>
        </div>
      `;

      container.querySelector("#report-retry")
        ?.addEventListener("click", loadReports);
    }
  }

  createForm.addEventListener("submit", async event => {
    event.preventDefault();

    const button = createForm.querySelector(
      'button[type="submit"]'
    );

    const formData = new FormData(createForm);

    const report = {
      school_id: schoolId,
      report_title: formData.get("report_title"),
      student_id: formData.get("student_id"),
      class_id: formData.get("class_id"),
      academic_year_id: formData.get("academic_year_id"),
      term_id: formData.get("term_id"),
      grading_profile_id:
        formData.get("grading_profile_id") || null
    };

    button.disabled = true;
    button.textContent = "Creating...";

    try {
      await createReportCard(report);
      createForm.reset();

      showMessage(
        container,
        "Draft report created successfully.",
        "success"
      );

      await loadReports();
    } catch (error) {
      showMessage(
        container,
        error.message || "Could not create report.",
        "error"
      );
    } finally {
      button.disabled = false;
      button.textContent = "Create draft report";
    }
  });

  reportList.addEventListener("click", async event => {
    const button = event.target.closest("[data-report-action]");

    if (!button) return;

    const action = button.dataset.reportAction;
    const reportId = button.dataset.reportId;

    button.disabled = true;

    try {
      if (action === "view") {
        const report = await getReportCard(reportId, schoolId);

        showMessage(
          container,
          `Report: ${report.report_title} | Status: ${report.status}`,
          "info"
        );
      }

      if (action === "review") {
        await reviewReportCard(reportId, schoolId);
        showMessage(container, "Report marked as reviewed.", "success");
      }

      if (action === "publish") {
        const confirmed = window.confirm(
          "Publish this report card?"
        );

        if (!confirmed) return;

        await publishReportCard(reportId, schoolId);
        showMessage(container, "Report published.", "success");
      }

      if (action === "unpublish") {
        const confirmed = window.confirm(
          "Unpublish this report card?"
        );

        if (!confirmed) return;

        await unpublishReportCard(reportId, schoolId);
        showMessage(container, "Report unpublished.", "success");
      }

      await loadReports();
    } catch (error) {
      showMessage(
        container,
        error.message || "Report action failed.",
        "error"
      );
    } finally {
      button.disabled = false;
    }
  });

  refreshButton.addEventListener("click", loadReports);

  await loadReports();
}
