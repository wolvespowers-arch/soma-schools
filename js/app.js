import {
  registerUser,
  loginUser,
  logoutUser,
  sendPasswordReset,
  listenToAuthChanges
} from "./auth.js";

import { supabase, isSupabaseReady } from "./supabase.js";
import { createSchool } from "./schools.js";

import {
  getSchoolWorkspaces,
  updateSchoolWorkspace
} from "./workspace.js";

import {
  renderAcademicManagement
} from "./academic-ui.js";

const app = document.getElementById("app");
const toastContainer = document.getElementById("toast-container");

let currentMode = "login";
let currentSession = null;
let renderingVersion = 0;

function loadAcademicStyles() {
  if (document.getElementById("academic-styles")) return;

  const link = document.createElement("link");
  link.id = "academic-styles";
  link.rel = "stylesheet";
  link.href = "css/academic.css";

  document.head.appendChild(link);
}

function escapeHTML(value = "") {
  return String(value).replace(/[&<>"']/g, char => ({
    "&": "&amp;",
    "<": "&lt;",
    ">": "&gt;",
    '"': "&quot;",
    "'": "&#039;"
  })[char]);
}

function showToast(message) {
  const toast = document.createElement("div");
  toast.className = "toast";
  toast.textContent = message;

  if (toastContainer) {
    toastContainer.appendChild(toast);
    setTimeout(() => toast.remove(), 4000);
  }
}

function renderLoading() {
  app.innerHTML = `
    <div class="app-loading">
      <div class="loading-logo">S</div>
      <h2>Soma Schools</h2>
      <p>Preparing your school workspace...</p>
    </div>
  `;
}

function renderAuth(mode = "login") {
  currentMode = mode;

  const isRegister = mode === "register";

  app.innerHTML = `
    <main class="auth-page">
      <section class="auth-brand">
        <div class="loading-logo">S</div>
        <h1>Soma Schools</h1>
        <p>Smarter Assessments. Better Learning.</p>

        <div class="auth-message">
          <h2>Better school management starts here.</h2>
          <p>
            Manage assessments, understand performance
            and support better learning.
          </p>
        </div>
      </section>

      <section class="auth-panel">
        <div class="auth-card card">
          <div class="auth-heading">
            <span class="badge">SOMA SCHOOLS</span>
            <h2>${isRegister ? "Create your account" : "Welcome back"}</h2>
            <p class="text-muted">
              ${
                isRegister
                  ? "Get started with your Soma Schools account."
                  : "Sign in to continue to your workspace."
              }
            </p>
          </div>

          <form id="auth-form">
            ${
              isRegister
                ? `
                  <div class="form-group">
                    <label class="label" for="full-name">
                      Full name
                    </label>
                    <input
                      class="input"
                      id="full-name"
                      name="fullName"
                      type="text"
                      placeholder="Enter your full name"
                      autocomplete="name"
                      required
                    >
                  </div>
                `
                : ""
            }

            <div class="form-group">
              <label class="label" for="email">
                Email address
              </label>
              <input
                class="input"
                id="email"
                name="email"
                type="email"
                placeholder="you@example.com"
                autocomplete="email"
                required
              >
            </div>

            <div class="form-group">
              <label class="label" for="password">
                Password
              </label>
              <input
                class="input"
                id="password"
                name="password"
                type="password"
                placeholder="Enter your password"
                autocomplete="${isRegister ? "new-password" : "current-password"}"
                minlength="8"
                required
              >
            </div>

            ${
              isRegister
                ? `
                  <p class="text-muted form-hint">
                    Use at least 8 characters for your password.
                  </p>
                `
                : `
                  <button
                    type="button"
                    class="text-button"
                    id="forgot-password"
                  >
                    Forgot password?
                  </button>
                `
            }

            <button class="btn btn-primary auth-submit" type="submit">
              ${isRegister ? "Create account" : "Sign in"}
            </button>
          </form>

          <div class="auth-switch">
            <span class="text-muted">
              ${
                isRegister
                  ? "Already have an account?"
                  : "New to Soma Schools?"
              }
            </span>

            <button
              type="button"
              class="text-button"
              id="switch-mode"
            >
              ${isRegister ? "Sign in" : "Create an account"}
            </button>
          </div>

          <p class="auth-footer">
            By continuing, you agree to use Soma Schools responsibly.
          </p>
        </div>
      </section>
    </main>
  `;

  document.getElementById("switch-mode").addEventListener("click", () => {
    renderAuth(isRegister ? "login" : "register");
  });

  document.getElementById("auth-form").addEventListener(
    "submit",
    handleAuth
  );

  document.getElementById("forgot-password")?.addEventListener(
    "click",
    handlePasswordReset
  );
}

async function handleAuth(event) {
  event.preventDefault();

  const form = event.currentTarget;
  const button = form.querySelector('button[type="submit"]');
  const formData = new FormData(form);

  const email = formData.get("email");
  const password = formData.get("password");
  const fullName = formData.get("fullName");

  button.disabled = true;
  button.textContent = "Please wait...";

  try {
    if (currentMode === "register") {
      const data = await registerUser({
        fullName,
        email,
        password
      });

      if (!data.session) {
        showToast(
          "Account created! Check your email to confirm registration."
        );
        renderAuth("login");
      } else {
        showToast("Account created successfully!");
      }
    } else {
      await loginUser({ email, password });
      showToast("Signed in successfully!");
    }
  } catch (error) {
    showToast(error.message || "Something went wrong.");
  } finally {
    if (document.body.contains(button)) {
      button.disabled = false;
      button.textContent =
        currentMode === "register" ? "Create account" : "Sign in";
    }
  }
}

async function handlePasswordReset() {
  const email = document.getElementById("email").value.trim();

  if (!email) {
    showToast("Enter your email address first.");
    return;
  }

  try {
    await sendPasswordReset(email);
    showToast("Password recovery email sent. Check your inbox.");
  } catch (error) {
    showToast(error.message || "Could not send recovery email.");
  }
}

function renderWorkspaceCards(workspaces) {
  if (!workspaces.length) {
    return `
      <section class="workspace-card card">
        <h2>No school workspaces yet</h2>
        <p class="text-muted">
          Create your first school workspace to get started.
        </p>
      </section>
    `;
  }

  return workspaces.map(membership => {
    const school = Array.isArray(membership.schools)
      ? membership.schools[0]
      : membership.schools;

    if (!school) return "";

    const canEdit = [
      "owner",
      "school_admin"
    ].includes(membership.role);

    return `
      <article class="workspace-card card">
        <span class="badge">SCHOOL WORKSPACE</span>

        <h2>${escapeHTML(school.name)}</h2>

        <p class="text-muted">
          ${escapeHTML(school.country || "Uganda")}
        </p>

        <div class="workspace-status">
          <span class="badge">
            ${escapeHTML(membership.role.replace("_", " ").toUpperCase())}
          </span>

          <span class="text-muted">
            ${escapeHTML(membership.status)}
          </span>
        </div>

        ${
          canEdit
            ? `
              <div class="academic-entry">
                <button
                  type="button"
                  class="btn btn-primary open-academic-button"
                  data-school-id="${escapeHTML(school.id)}"
                >
                  Academic Management
                </button>
              </div>

              <form
                class="edit-school-form"
                data-school-id="${escapeHTML(school.id)}"
              >
                <div class="form-group">
                  <label class="label">
                    School name
                  </label>

                  <input
                    class="input"
                    name="schoolName"
                    type="text"
                    value="${escapeHTML(school.name)}"
                    maxlength="150"
                    required
                  >
                </div>

                <button class="btn btn-secondary" type="submit">
                  Save school name
                </button>
              </form>
            `
            : ""
        }
      </article>
    `;
  }).join("");
}

function renderDashboard(user, workspaces = []) {
  const displayName =
    user.user_metadata?.display_name ||
    user.email?.split("@")[0] ||
    "User";

  app.innerHTML = `
    <main class="dashboard-page">
      <header class="dashboard-header">
        <div class="brand">
          <div class="loading-logo">S</div>
          <div>
            <h1>Soma Schools</h1>
            <p class="text-muted">Your school workspaces</p>
          </div>
        </div>

        <button class="btn btn-secondary" id="logout-button">
          Sign out
        </button>
      </header>

      <section class="welcome-section">
        <span class="badge">YOUR WORKSPACE</span>
        <h2>Welcome, ${escapeHTML(displayName)}!</h2>
        <p class="text-muted">
          Manage your schools from one place.
        </p>
      </section>

      <section>
        <h2 class="section-title">My schools</h2>

        <div class="bento-grid">
          ${renderWorkspaceCards(workspaces)}
        </div>
      </section>

      <section class="workspace-card card">
        <h2>Create another school workspace</h2>

        <p class="text-muted">
          You can create another workspace if you manage
          more than one school.
        </p>

        <form id="school-form">
          <div class="form-group">
            <label class="label" for="school-name">
              School name
            </label>

            <input
              class="input"
              id="school-name"
              name="schoolName"
              type="text"
              placeholder="Enter your school's full name"
              maxlength="150"
              required
            >
          </div>

          <button
            class="btn btn-primary auth-submit"
            id="create-school-button"
            type="submit"
          >
            Create school workspace
          </button>
        </form>

        <div class="workspace-status">
          <span class="badge">Account connected</span>
          <span class="text-muted">Secure school access</span>
        </div>
      </section>

      <footer class="dashboard-footer">
        Soma Schools · Smarter Assessments. Better Learning.
      </footer>
    </main>
  `;

  document.getElementById("logout-button").addEventListener(
    "click",
    async () => {
      try {
        await logoutUser();
        showToast("You have signed out.");
      } catch (error) {
        showToast(error.message || "Sign out failed.");
      }
    }
  );

  document.getElementById("school-form").addEventListener(
    "submit",
    handleSchoolCreation
  );

  document.querySelectorAll(".edit-school-form").forEach(form => {
    form.addEventListener("submit", handleSchoolUpdate);
  });

  document.querySelectorAll(".open-academic-button").forEach(button => {
    button.addEventListener("click", async () => {
      const schoolId = button.dataset.schoolId;

      button.disabled = true;
      button.textContent = "Opening...";

      try {
        await renderAcademicManagement(
          app,
          schoolId,
          () => renderApp(currentSession)
        );
      } catch (error) {
        showToast(
          error.message || "Could not open academic management."
        );

        await renderApp(currentSession);
      }
    });
  });
}

async function handleSchoolCreation(event) {
  event.preventDefault();

  const form = event.currentTarget;
  const button = document.getElementById("create-school-button");
  const formData = new FormData(form);

  const schoolName = String(
    formData.get("schoolName") || ""
  ).trim();

  if (schoolName.length < 2) {
    showToast("School name must contain at least 2 characters.");
    return;
  }

  button.disabled = true;
  button.textContent = "Creating workspace...";

  try {
    await createSchool(schoolName);

    showToast("School workspace created successfully!");

    await renderApp(currentSession);
  } catch (error) {
    showToast(error.message || "Could not create your school.");

    button.disabled = false;
    button.textContent = "Create school workspace";
  }
}

async function handleSchoolUpdate(event) {
  event.preventDefault();

  const form = event.currentTarget;
  const button = form.querySelector('button[type="submit"]');
  const schoolId = form.dataset.schoolId;

  const formData = new FormData(form);
  const name = String(formData.get("schoolName") || "").trim();

  if (name.length < 2) {
    showToast("School name must contain at least 2 characters.");
    return;
  }

  button.disabled = true;
  button.textContent = "Saving...";

  try {
    await updateSchoolWorkspace(schoolId, { name });

    showToast("School name updated successfully!");

    await renderApp(currentSession);
  } catch (error) {
    showToast(error.message || "Could not update school.");

    button.disabled = false;
    button.textContent = "Save school name";
  }
}

async function renderApp(session) {
  const version = ++renderingVersion;

  currentSession = session;

  if (!session?.user) {
    renderAuth("login");
    return;
  }

  renderLoading();

  try {
    const workspaces = await Promise.race([
      getSchoolWorkspaces(),
      new Promise((_, reject) => {
        setTimeout(() => {
          reject(
            new Error(
              "Workspace request timed out. Please check your Supabase connection and school membership."
            )
          );
        }, 15000);
      })
    ]);

    if (version !== renderingVersion) return;

    renderDashboard(session.user, workspaces);
  } catch (error) {
    if (version !== renderingVersion) return;

    app.innerHTML = `
      <main class="dashboard-page">
        <header class="dashboard-header">
          <h1>Soma Schools</h1>
          <button class="btn btn-secondary" id="logout-button">
            Sign out
          </button>
        </header>

        <section class="workspace-card card">
          <h2>Could not load your workspaces</h2>
          <p class="text-muted">
            ${escapeHTML(error.message || "Please try again.")}
          </p>

          <button class="btn btn-primary" id="retry-button">
            Try again
          </button>
        </section>
      </main>
    `;

    document.getElementById("retry-button").addEventListener(
      "click",
      () => renderApp(currentSession)
    );

    document.getElementById("logout-button").addEventListener(
      "click",
      async () => {
        try {
          await logoutUser();
        } catch (logoutError) {
          showToast(logoutError.message || "Sign out failed.");
        }
      }
    );
  }
}


async function initApp() {
  renderLoading();
  loadAcademicStyles();

  if (!isSupabaseReady()) {
    renderAuth("login");
    showToast(
      "Add your Supabase URL and publishable key in js/config.js."
    );
    return;
  }

  try {
    // First, check whether a session already exists.
    const { data, error } = await supabase.auth.getSession();

    if (error) throw error;

    await renderApp(data.session);

    // Then listen for future sign-ins and sign-outs.
    listenToAuthChanges((event, session) => {
      setTimeout(() => {
        renderApp(session);
      }, 0);
    });

  } catch (error) {
    console.error("Soma Schools startup error:", error);
    renderAuth("login");
    showToast(
      error.message || "Could not initialize Soma Schools."
    );
  }
}
console.log("SOMA APP: JavaScript loaded successfully");
document.getElementById("app").innerHTML =
  "<h2>Soma JavaScript is running</h2>";

initApp().catch(error => {
  console.error("SOMA APP STARTUP ERROR:", error);
  document.getElementById("app").innerHTML =
    "<h2>Application startup failed</h2><p>Check the browser console.</p>";
});
