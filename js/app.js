
/* =========================================
   SOMA SCHOOLS
   MAIN APPLICATION CONTROLLER
   File: js/app.js
========================================= */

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
  renderAcademicManagement
} from "./academic-ui.js";


/* =========================================
   APPLICATION STATE
========================================= */

const app =
  document.getElementById("app-content") ||
  document.getElementById("app");

let toastContainer =
  document.getElementById("toast-container");

let currentMode = "login";
let currentSession = null;
let renderingVersion = 0;
let authSubscription = null;


/* =========================================
   INITIAL SETUP
========================================= */

function ensureToastContainer() {
  if (toastContainer) return;

  toastContainer = document.createElement("div");
  toastContainer.id = "toast-container";

  Object.assign(toastContainer.style, {
    position: "fixed",
    top: "18px",
    right: "16px",
    zIndex: "9999",
    display: "flex",
    flexDirection: "column",
    gap: "10px",
    maxWidth: "min(360px, calc(100vw - 32px))"
  });

  document.body.appendChild(toastContainer);
}


function loadAcademicStyles() {
  if (document.getElementById("academic-styles")) {
    return;
  }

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


/* =========================================
   NOTIFICATIONS
========================================= */

function showToast(message, type = "info") {
  ensureToastContainer();

  const toast = document.createElement("div");

  const backgrounds = {
    success: "#F0FDF4",
    error: "#FEF2F2",
    info: "#EFF6FF"
  };

  const colors = {
    success: "#166534",
    error: "#991B1B",
    info: "#1D4ED8"
  };

  toast.textContent = String(message);

  Object.assign(toast.style, {
    padding: "13px 16px",
    borderRadius: "13px",
    background: backgrounds[type] || backgrounds.info,
    color: colors[type] || colors.info,
    border: "1px solid rgba(148,163,184,.2)",
    boxShadow: "0 8px 24px rgba(15,23,42,.09)",
    fontSize: "13px",
    fontWeight: "600",
    lineHeight: "1.5"
  });

  toastContainer.appendChild(toast);

  setTimeout(() => toast.remove(), 4000);
}


/* =========================================
   LOADING SCREEN
========================================= */

function renderLoading(message = "Preparing your school workspace...") {
  if (!app) return;

  app.innerHTML = `
    <main class="app-loading">
      <div class="loading-brand">
        <img
          src="assets/logo.svg"
          class="loading-logo"
          alt="Soma Schools logo"
        >

        <div class="loading-brand-text">
          Soma Schools
        </div>
      </div>

      <div class="loading-indicator"></div>

      <p class="loading-message">
        ${escapeHTML(message)}
      </p>
    </main>
  `;
}


/* =========================================
   AUTHENTICATION SCREEN
========================================= */

function renderAuth(mode = "login") {
  currentMode = mode;

  const isRegister = mode === "register";

  app.innerHTML = `
    <main class="auth-page">

      <section class="auth-brand">

        <img
          src="assets/logo.svg"
          class="loading-logo"
          alt="Soma Schools"
        >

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

            <span class="badge badge-primary">
              SOMA SCHOOLS
            </span>

            <h2>
              ${isRegister
                ? "Create your account"
                : "Welcome back"}
            </h2>

            <p class="text-muted">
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
                  placeholder="Enter your full name"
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
                placeholder="you@example.com"
                autocomplete="email"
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
                placeholder="Enter your password"
                autocomplete="${isRegister
                  ? "new-password"
                  : "current-password"}"
                minlength="8"
                required
              >

            </div>


            ${isRegister ? `
              <p class="form-hint text-muted">
                Use at least 8 characters for your password.
              </p>
            ` : `
              <button
                type="button"
                class="text-button"
                id="forgot-password"
              >
                Forgot password?
              </button>
            `}


            <button
              class="btn btn-primary btn-block auth-submit"
              type="submit"
            >
              ${isRegister ? "Create account" : "Sign in"}
            </button>

          </form>


          <div class="auth-switch">

            <span class="text-muted">
              ${isRegister
                ? "Already have an account?"
                : "New to Soma Schools?"}
            </span>

            <button
              type="button"
              class="text-button"
              id="switch-mode"
            >
              ${isRegister
                ? "Sign in"
                : "Create an account"}
            </button>

          </div>


          <p class="auth-footer">
            Soma Schools · Smarter Assessments. Better Learning.
          </p>

        </div>

      </section>

    </main>
  `;


  document
    .getElementById("switch-mode")
    .addEventListener("click", () => {
      renderAuth(isRegister ? "login" : "register");
    });


  document
    .getElementById("auth-form")
    .addEventListener("submit", handleAuth);


  document
    .getElementById("forgot-password")
    ?.addEventListener("click", handlePasswordReset);
}


/* =========================================
   LOGIN AND REGISTRATION
========================================= */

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

      const result = await register({
        fullName,
        email,
        password
      });

      if (result.confirmationRequired) {
        showToast(
          "Account created! Check your email to confirm registration.",
          "success"
        );

        renderAuth("login");
        return;
      }

      showToast("Account created successfully!", "success");

      await renderApp(result.session);

    } else {

      const result = await login({
        email,
        password
      });

      showToast("Signed in successfully!", "success");

      await renderApp(result.session);
    }

  } catch (error) {

    showToast(
      error.message || "Something went wrong.",
      "error"
    );

  } finally {

    if (document.body.contains(button)) {
      button.disabled = false;

      button.textContent =
        currentMode === "register"
          ? "Create account"
          : "Sign in";
    }
  }
}


/* =========================================
   PASSWORD RECOVERY
========================================= */

async function handlePasswordReset() {
  const emailInput = document.getElementById("email");

  const email = emailInput?.value.trim();

  if (!email) {
    showToast("Enter your email address first.", "error");
    emailInput?.focus();
    return;
  }

  try {

    await resetPassword(email);

    showToast(
      "Password recovery email sent. Check your inbox.",
      "success"
    );

  } catch (error) {

    showToast(
      error.message || "Could not send recovery email.",
      "error"
    );
  }
}


/* =========================================
   WORKSPACE CARDS
========================================= */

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

        <span class="badge badge-primary">
          SCHOOL WORKSPACE
        </span>

        <h2>${escapeHTML(school.name)}</h2>

        <p class="text-muted">
          ${escapeHTML(school.country || "Uganda")}
        </p>


        <div class="workspace-status">

          <span class="badge badge-neutral">
            ${escapeHTML(
              String(membership.role || "")
                .replaceAll("_", " ")
                .toUpperCase()
            )}
          </span>

          <span class="text-muted">
            ${escapeHTML(membership.status || "")}
          </span>

        </div>


        <button
          type="button"
          class="btn btn-primary open-academic-button"
          data-school-id="${escapeHTML(school.id)}"
        >
          Open Academic Management
        </button>


        ${canEdit ? `

          <form
            class="edit-school-form"
            data-school-id="${escapeHTML(school.id)}"
          >

            <div class="form-group">

              <label class="form-label">
                School name
              </label>

              <input
                class="form-control"
                name="schoolName"
                type="text"
                value="${escapeHTML(school.name)}"
                maxlength="150"
                required
              >

            </div>

            <button
              class="btn btn-secondary"
              type="submit"
            >
              Save school name
            </button>

          </form>

        ` : ""}

      </article>
    `;

  }).join("");
}


/* =========================================
   DASHBOARD
========================================= */

function renderDashboard(user, workspaces = []) {

  const displayName =
    user.user_metadata?.full_name ||
    user.user_metadata?.display_name ||
    user.email?.split("@")[0] ||
    "User";

  app.innerHTML = `

    <main class="dashboard-page">

      <header class="dashboard-header">

        <div class="brand">

          <img
            src="assets/logo.svg"
            alt="Soma Schools"
          >

          <div>
            <h1>Soma Schools</h1>
            <p class="text-muted">
              Your school workspaces
            </p>
          </div>

        </div>

        <button
          class="btn btn-secondary"
          id="logout-button"
        >
          Sign out
        </button>

      </header>


      <section class="welcome-section">

        <span class="badge badge-primary">
          YOUR WORKSPACE
        </span>

        <h2>
          Welcome, ${escapeHTML(displayName)}!
        </h2>

        <p class="text-muted">
          Manage your schools from one place.
        </p>

      </section>


      <section class="section">

        <div class="section-header">
          <h2 class="section-title">My schools</h2>
        </div>

        <div class="bento-grid">
          ${renderWorkspaceCards(workspaces)}
        </div>

      </section>


      <section class="workspace-card card section">

        <h2>Create another school workspace</h2>

        <p class="text-muted">
          Create another workspace if you manage
          more than one school.
        </p>


        <form id="school-form">

          <div class="form-group">

            <label
              class="form-label"
              for="school-name"
            >
              School name
            </label>

            <input
              class="form-control"
              id="school-name"
              name="schoolName"
              type="text"
              placeholder="Enter your school's full name"
              maxlength="150"
              required
            >

          </div>


          <button
            class="btn btn-primary"
            id="create-school-button"
            type="submit"
          >
            Create school workspace
          </button>

        </form>

      </section>


      <footer class="dashboard-footer">
        Soma Schools · Smarter Assessments. Better Learning.
      </footer>

    </main>
  `;


  document
    .getElementById("logout-button")
    .addEventListener("click", handleLogout);


  document
    .getElementById("school-form")
    .addEventListener("submit", handleSchoolCreation);


  document
    .querySelectorAll(".edit-school-form")
    .forEach(form => {
      form.addEventListener("submit", handleSchoolUpdate);
    });


  document
    .querySelectorAll(".open-academic-button")
    .forEach(button => {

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
            error.message || "Could not open academic management.",
            "error"
          );

          await renderApp(currentSession);
        }
      });
    });
}


/* =========================================
   LOGOUT
========================================= */

async function handleLogout() {
  try {

    await logout();

    currentSession = null;

    showToast("You have signed out.", "success");

    await renderApp(null);

  } catch (error) {

    showToast(
      error.message || "Sign out failed.",
      "error"
    );
  }
}


/* =========================================
   CREATE SCHOOL
========================================= */

async function handleSchoolCreation(event) {
  event.preventDefault();

  const form = event.currentTarget;

  const button =
    document.getElementById("create-school-button");

  const formData = new FormData(form);

  const schoolName = String(
    formData.get("schoolName") || ""
  ).trim();

  if (schoolName.length < 2) {
    showToast(
      "School name must contain at least 2 characters.",
      "error"
    );
    return;
  }

  button.disabled = true;
  button.textContent = "Creating workspace...";

  try {

    await createSchool(schoolName);

    showToast(
      "School workspace created successfully!",
      "success"
    );

    await renderApp(currentSession);

  } catch (error) {

    showToast(
      error.message || "Could not create your school.",
      "error"
    );

    button.disabled = false;
    button.textContent = "Create school workspace";
  }
}


/* =========================================
   UPDATE SCHOOL
========================================= */

async function handleSchoolUpdate(event) {
  event.preventDefault();

  const form = event.currentTarget;

  const button =
    form.querySelector('button[type="submit"]');

  const schoolId = form.dataset.schoolId;

  const formData = new FormData(form);

  const name = String(
    formData.get("schoolName") || ""
  ).trim();

  if (name.length < 2) {
    showToast("School name is too short.", "error");
    return;
  }

  button.disabled = true;
  button.textContent = "Saving...";

  try {

    await updateSchoolWorkspace(
      schoolId,
      { name }
    );

    showToast(
      "School name updated successfully!",
      "success"
    );

    await renderApp(currentSession);

  } catch (error) {

    showToast(
      error.message || "Could not update school.",
      "error"
    );

    button.disabled = false;
    button.textContent = "Save school name";
  }
}


/* =========================================
   MAIN APPLICATION RENDERER
========================================= */

async function renderApp(session) {

  const version = ++renderingVersion;

  currentSession = session;

  if (!session?.user) {
    renderAuth("login");
    return;
  }

  renderLoading("Loading your school workspaces...");

  try {

    const workspaces = await getSchoolWorkspaces();

    if (version !== renderingVersion) return;

    renderDashboard(session.user, workspaces || []);

  } catch (error) {

    if (version !== renderingVersion) return;

    app.innerHTML = `

      <main class="dashboard-page">

        <header class="dashboard-header">

          <h1>Soma Schools</h1>

          <button
            class="btn btn-secondary"
            id="logout-button"
          >
            Sign out
          </button>

        </header>


        <section class="workspace-card card">

          <h2>Could not load your workspaces</h2>

          <p class="text-muted">
            ${escapeHTML(
              error.message || "Please try again."
            )}
          </p>

          <button
            class="btn btn-primary"
            id="retry-button"
          >
            Try again
          </button>

        </section>

      </main>
    `;


    document
      .getElementById("retry-button")
      .addEventListener("click", () => {
        renderApp(currentSession);
      });


    document
      .getElementById("logout-button")
      .addEventListener("click", handleLogout);
  }
}


/* =========================================
   AUTHENTICATION STATE CHANGES
========================================= */

function setupAuthListener() {

  if (authSubscripti
