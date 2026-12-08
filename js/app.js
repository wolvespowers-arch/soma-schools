
/* ==========================================
   SOMA SCHOOLS
   MAIN APPLICATION CONTROLLER
   PART 1 OF 4
   ========================================== */

import {
  register,
  login,
  logout,
  resetPassword,
  listenToAuthChanges
} from "./auth.js";

import {
  supabase,
  isSupabaseReady
} from "./supabase.js";

import { createSchool } from "./schools.js";

import {
  getSchoolWorkspaces,
  updateSchoolWorkspace
} from "./workspace.js";

import {
  
await renderAcademicManagement(
  app,
  school.id,
  () => handleOpenWorkspace(school.id)
);

/* ==========================================
   APPLICATION STATE
   ========================================== */

const app =
  document.getElementById("app-content") ||
  document.getElementById("app");

let currentMode = "login";
let currentSession = null;
let renderingVersion = 0;
let authSubscription = null;


/* ==========================================
   UTILITIES
   ========================================== */

function escapeHTML(value = "") {
  return String(value).replace(/[&<>"']/g, char => ({
    "&": "&amp;",
    "<": "&lt;",
    ">": "&gt;",
    '"': "&quot;",
    "'": "&#039;"
  })[char]);
}


function showToast(message, type = "info") {
  let container = document.getElementById("toast-container");

  if (!container) {
    container = document.createElement("div");
    container.id = "toast-container";

    Object.assign(container.style, {
      position: "fixed",
      top: "18px",
      right: "16px",
      zIndex: "9999",
      display: "flex",
      flexDirection: "column",
      gap: "10px",
      maxWidth: "min(360px, calc(100vw - 32px))"
    });

    document.body.appendChild(container);
  }

  const colors = {
    success: ["#F0FDF4", "#166534"],
    error: ["#FEF2F2", "#991B1B"],
    info: ["#EFF6FF", "#1D4ED8"]
  };

  const [background, color] = colors[type] || colors.info;

  const toast = document.createElement("div");
  toast.textContent = String(message);

  Object.assign(toast.style, {
    padding: "13px 16px",
    borderRadius: "13px",
    background,
    color,
    boxShadow: "0 8px 24px rgba(15,23,42,.09)",
    fontSize: "13px",
    fontWeight: "600"
  });

  container.appendChild(toast);

  setTimeout(() => toast.remove(), 4000);
}

function renderLoading(message = "Preparing your school workspace...") {
  const loading = document.getElementById("app-loading");

  if (loading) {
    loading.style.display = "flex";

    const messageElement =
      loading.querySelector(".loading-message");

    if (messageElement) {
      messageElement.textContent = message;
    }
  }

  if (app) {
    app.innerHTML = "";
  }
}

function loadAcademicStyles() {
  if (document.getElementById("academic-styles")) return;

  const link = document.createElement("link");
  link.id = "academic-styles";
  link.rel = "stylesheet";
  link.href = "css/academic.css";

  document.head.appendChild(link);
}


/* ==========================================
   AUTHENTICATION SCREEN
   ========================================== */

function renderAuth(mode = "login") {
  currentMode = mode;

  // Hide the initial loading screen
  const loading = document.getElementById("app-loading");

  if (loading) {
    loading.style.display = "none";
  }

  const isRegister = mode === "register";

  app.innerHTML = `
    <main class="auth-page">
      <section class="auth-panel">

        <div class="auth-brand">
          <img src="assets/logo.svg" alt="Soma Schools">

          <h1>Soma Schools</h1>
          <p>Smarter Assessments. Better Learning.</p>
        </div>

        <div class="auth-card">

          <div class="auth-heading">
            <span class="badge badge-primary">
              SOMA SCHOOLS
            </span>

            <h2>
              ${isRegister ? "Create your account" : "Welcome back"}
            </h2>

            <p>
              ${isRegister
                ? "Get started with your Soma Schools account."
                : "Sign in to continue to your workspace."}
            </p>
          </div>

          <form id="auth-form">

            ${isRegister ? `
              <div class="form-group">
                <label class="form-label" for="full-name">
                  Full name
                </label>

                <input
                  class="form-control"
                  id="full-name"
                  name="fullName"
                  type="text"
                  autocomplete="name"
                  maxlength="120"
                  required
                >
              </div>
            ` : ""}

            <div class="form-group">
              <label class="form-label" for="email">
                Email address
              </label>

              <input
                class="form-control"
                id="email"
                name="email"
                type="email"
                autocomplete="email"
                placeholder="you@example.com"
                required
              >
            </div>

            <div class="form-group">
              <label class="form-label" for="password">
                Password
              </label>

              <input
                class="form-control"
                id="password"
                name="password"
                type="password"
                autocomplete="${isRegister ? "new-password" : "current-password"}"
                minlength="8"
                required
              >
            </div>

            ${!isRegister ? `
              <button
                type="button"
                class="text-button"
                id="forgot-password"
              >
                Forgot password?
              </button>
            ` : `
              <p class="form-help">
                Use at least 8 characters.
              </p>
            `}

            <button
              class="btn btn-primary btn-block auth-submit"
              type="submit"
            >
              ${isRegister ? "Create account" : "Sign in"}
            </button>

          </form>

          <div class="auth-switch">
            <span>
              ${isRegister
                ? "Already have an account?"
                : "New to Soma Schools?"}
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
            Soma Schools · Smarter Assessments. Better Learning.
          </p>

        </div>
      </section>
    </main>
  `;

  document.getElementById("switch-mode")
    ?.addEventListener("click", () => {
      renderAuth(isRegister ? "login" : "register");
    });

  document.getElementById("auth-form")
    ?.addEventListener("submit", handleAuth);

  document.getElementById("forgot-password")
    ?.addEventListener("click", handlePasswordReset);
}


async function handleAuth(event) {
  event.preventDefault();

  const form = event.currentTarget;
  const fullName = form.querySelector("#full-name")?.value.trim() || "";
  const email = form.querySelector("#email")?.value.trim() || "";
  const password = form.querySelector("#password")?.value || "";
  const submitButton = form.querySelector('button[type="submit"]');

  if (!email || !password) {
    showToast("Please enter your email and password.", "error");
    return;
  }

  if (currentMode === "register" && !fullName) {
    showToast("Please enter your full name.", "error");
    return;
  }

  if (submitButton) {
    submitButton.disabled = true;
    submitButton.textContent = "Please wait...";
  }

  try {
    if (currentMode === "register") {
      await register({ fullName, email, password });
      showToast("Account created. Check your email if confirmation is required.");
    } else {
      await login({ email, password });
      showToast("Welcome back!");
    }
  } catch (error) {
    console.error("Authentication error:", error);
    showToast(error.message || "Authentication failed.", "error");
  } finally {
    if (submitButton) {
      submitButton.disabled = false;
      submitButton.textContent =
        currentMode === "register" ? "Create account" : "Sign in";
    }
  }
}

async function handlePasswordReset() {
  const email = document.querySelector("#email")?.value.trim();

  if (!email) {
    showToast("Enter your email address first.", "error");
    return;
  }

  try {
    await resetPassword(email);
    showToast("Password reset instructions have been sent.");
  } catch (error) {
    console.error("Password reset error:", error);
    showToast(error.message || "Could not send reset instructions.", "error");
  }
}

function renderWorkspaceCards(workspaces = []) {
  if (!workspaces.length) {
    return `
      <div class="empty-state">
        <div class="empty-state-icon">🏫</div>
        <h3>No school workspace yet</h3>
        <p>Create your school's workspace to get started with Soma Schools.</p>
      </div>
    `;
  }

  return workspaces.map((membership) => {
    const school = membership.schools || {};

    return `
      <article class="workspace-card">
        <div class="workspace-card-top">
          <div class="icon-container">🏫</div>
          <span class="status-badge">
            ${escapeHTML(membership.role || "Member")}
          </span>
        </div>

        <h3>${escapeHTML(school.name || "Unnamed school")}</h3>

        <p class="text-muted">
          ${escapeHTML(school.country || "Uganda")}
        </p>

        <button
          class="btn btn-primary workspace-open"
          data-school-id="${escapeHTML(school.id || "")}"
          type="button"
        >
          Open workspace
        </button>
      </article>
    `;
  }).join("");
}
function hideLoadingScreen() {
  const loading = document.getElementById("app-loading");

  if (loading) {
    loading.style.display = "none";
  }
}
async function renderDashboard(session) {
  currentSession = session;

  const user = session?.user;

  if (!user) {
    renderAuth("login");
    return;
  }

  renderLoading("Loading your school workspaces...");

  try {
    const workspaces = await getSchoolWorkspaces();

    app.innerHTML = `
      <main class="dashboard-page">
        <header class="dashboard-header">
          <div class="brand">
            <img src="assets/logo.svg" alt="Soma Schools" class="brand-logo">
            <div>
              <h2>Soma Schools</h2>
              <p>Smarter Assessments. Better Learning.</p>
            </div>
          </div>

          <button id="logoutButton" class="btn btn-outline" type="button">
            Sign out
          </button>
        </header>

        <section class="welcome-section">
          <p class="eyebrow">YOUR SCHOOL PORTAL</p>
          <h1>Welcome to Soma Schools</h1>
          <p class="text-muted">
            Manage your school, assessments and learning records.
          </p>
        </section>

        <section class="dashboard-section">
          <div class="section-heading">
            <div>
              <h2>Your school workspaces</h2>
              <p class="text-muted">Choose a school to continue.</p>
            </div>
          </div>

          <div class="workspace-grid">
            ${renderWorkspaceCards(workspaces)}
          </div>
        </section>

        <section class="create-school-section">
          <h2>Create a school workspace</h2>
          <p class="text-muted">
            Set up a workspace for your school.
          </p>

          <form id="createSchoolForm" class="school-create-form">
            <label for="schoolName">School name</label>
            <input
              id="schoolName"
              name="schoolName"
              type="text"
              placeholder="Enter your school's name"
              required
            >
            <button class="btn btn-primary" type="submit">
              Create school
            </button>
          </form>
        </section>

        <footer class="dashboard-footer">
          <p>Soma Schools · Powered by Soma AI</p>
        </footer>
      </main>
    `;

    document.querySelector("#logoutButton")
      ?.addEventListener("click", handleLogout);
         hideLoadingScreen();
    document.querySelector("#createSchoolForm")
      ?.addEventListener("submit", handleCreateSchool);

    document.querySelectorAll(".workspace-open")
      .forEach((button) => {
        button.addEventListener("click", () => {
          handleOpenWorkspace(button.dataset.schoolId);
        });
      });

  } catch (error) {
    console.error("Dashboard error:", error);

    app.innerHTML = `
      <main class="dashboard-page">
        <section class="error-card">
          <h2>Could not load your school workspaces</h2>
          <p class="text-muted">${escapeHTML(error.message || "Please try again.")}</p>
          <button id="retryDashboard" class="btn btn-primary" type="button">
            Try again
          </button>
        </section>
      </main>
    `;
         hideLoadingScreen();
    document.querySelector("#retryDashboard")
      ?.addEventListener("click", () => renderDashboard(currentSession));
  }
}

async function handleLogout() {
  try {
    await logout();
    currentSession = null;
    renderAuth("login");
    showToast("You have signed out.");
  } catch (error) {
    console.error("Logout error:", error);
    showToast(error.message || "Could not sign out.", "error");
  }
}

async function handleCreateSchool(event) {
  event.preventDefault();

  const input = document.querySelector("#schoolName");
  const button = event.currentTarget.querySelector('button[type="submit"]');
  const schoolName = input?.value.trim();

  if (!schoolName) {
    showToast("Enter your school's name.", "error");
    return;
  }

  if (button) {
    button.disabled = true;
    button.textContent = "Creating...";
  }

  try {
    await createSchool(schoolName);
    showToast("School workspace created successfully!");
    await renderDashboard(currentSession);
  } catch (error) {
    console.error("Create school error:", error);
    showToast(error.message || "Could not create school.", "error");
  } finally {
    if (button) {
      button.disabled = false;
      button.textContent = "Create school";
    }
  }
}

async function handleOpenWorkspace(schoolId) {
  if (!schoolId) {
    showToast("School workspace not found.", "error");
    return;
  }

  try {
    const { data, error } = await supabase
      .from("school_memberships")
      .select("id, school_id, role, schools(id, name, country)")
      .eq("school_id", schoolId)
      .eq("status", "active")
      .single();

    if (error) throw error;

    const school = data.schools;

    app.innerHTML = `
      <main class="dashboard-page">
        <header class="dashboard-header">
          <div>
            <p class="eyebrow">SCHOOL WORKSPACE</p>
            <h1>${escapeHTML(school.name)}</h1>
            <p class="text-muted">${escapeHTML(data.role)}</p>
          </div>

          <button id="backToSchools" class="btn btn-outline" type="button">
            My schools
          </button>
        </header>

        <section class="dashboard-section">
          <h2>School management</h2>
          <div class="dashboard-grid">
            <button class="workspace-card" id="academicManagement" type="button">
              <span class="icon-container">📚</span>
              <h3>Academic management</h3>
              <p>Manage academic years, terms, classes and subjects.</p>
            </button>
          </div>
        </section>
      </main>
    `;

    document.querySelector("#backToSchools")
      ?.addEventListener("click", () => renderDashboard(currentSession));

    document.querySelector("#academicManagement")
  ?.addEventListener("click", async () => {
    try {
      await renderAcademicManagement(
        app,
        school.id,
        () => handleOpenWorkspace(school.id)
      );
    } catch (error) {
      console.error("Academic management error:", error);
      showToast("Could not open academic management.", "error");
    }
  });

  } catch (error) {
    console.error("Open workspace error:", error);
    showToast(error.message || "Could not open this workspace.", "error");
  }
}

async function renderApp(session) {
  currentSession = session;
  const version = ++renderingVersion;

  if (!session?.user) {
    renderAuth("login");
    return;
  }

  renderLoading("Preparing your school workspace...");

  try {
    await renderDashboard(session);

    if (version !== renderingVersion) return;
  } catch (error) {
    console.error("Application rendering error:", error);

    app.innerHTML = `
      <main class="dashboard-page">
        <section class="error-card">
          <h2>Something went wrong</h2>
          <p class="text-muted">
            ${escapeHTML(error.message || "Please refresh and try again.")}
          </p>
          <button id="returnToLogin" class="btn btn-primary" type="button">
            Return to login
          </button>
        </section>
      </main>
    `;

    document.querySelector("#returnToLogin")
      ?.addEventListener("click", () => renderAuth("login"));
  }
}

function setupAuthListener() {
  if (authSubscription) {
    authSubscription.unsubscribe();
  }

  authSubscription = listenToAuthChanges(({ event, session }) => {
    if (event === "INITIAL_SESSION") return;

    if (event === "SIGNED_IN" || event === "TOKEN_REFRESHED") {
      renderApp(session);
      return;
    }

    if (event === "SIGNED_OUT") {
      currentSession = null;
      renderingVersion++;
      renderAuth("login");
    }
  });
}

async function initApp() {
  try {
    if (!app) {
      throw new Error("The application container was not found.");
    }

    renderLoading();
    loadAcademicStyles();

    if (!isSupabaseReady || !supabase) {
      renderAuth("login");
      showToast("Supabase configuration is missing.", "error");
      return;
    }

    const { data, error } = await supabase.auth.getSession();

    if (error) throw error;

    setupAuthListener();

    if (data.session) {
      await renderApp(data.session);
    } else {
      renderAuth("login");
    }

  } catch (error) {
    console.error("Application startup failed:", error);

    app.innerHTML = `
      <main class="dashboard-page">
        <section class="error-card">
          <h2>Application startup failed</h2>
          <p class="text-muted">
            ${escapeHTML(error.message || "Please check the application configuration.")}
          </p>
          <button id="reloadApplication" class="btn btn-primary" type="button">
            Reload application
          </button>
        </section>
      </main>
    `;

    document.querySelector("#reloadApplication")
      ?.addEventListener("click", () => window.location.reload());
  }
}

initApp();

