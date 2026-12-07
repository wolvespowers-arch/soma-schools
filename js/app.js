
import {
  registerUser,
  loginUser,
  logoutUser,
  sendPasswordReset,
  listenToAuthChanges
} from "./auth.js";

import { isSupabaseReady } from "./supabase.js";

const app = document.getElementById("app");
const toastContainer = document.getElementById("toast-container");

let currentMode = "login";
let currentSession = null;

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

  toastContainer.appendChild(toast);

  setTimeout(() => toast.remove(), 4000);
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
              <label class="label" for="email">Email address</label>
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
              <label class="label" for="password">Password</label>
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

            <button type="button" class="text-button" id="switch-mode">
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

  document.getElementById("auth-form").addEventListener("submit", handleAuth);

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
        showToast("Account created! Check your email to confirm registration.");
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

function renderDashboard(user) {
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
            <p class="text-muted">Your school workspace</p>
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
          Your Soma Schools account is ready.
        </p>
      </section>

      <section class="workspace-card card">
        <h2>Let's set up your school.</h2>
        <p class="text-muted">
          Your next step is to create or join a school workspace.
          School management features will appear here as we build them.
        </p>
        <div class="workspace-status">
          <span class="badge">Account connected</span>
          <span class="text-muted">School setup pending</span>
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
}

function renderApp(session) {
  currentSession = session;

  if (session?.user) {
    renderDashboard(session.user);
  } else {
    renderAuth("login");
  }
}

async function initApp() {
  renderLoading();

  if (!isSupabaseReady()) {
    renderAuth("login");
    showToast("Add your Supabase URL and publishable key in js/config.js.");
    return;
  }

  try {
    listenToAuthChanges((event, session) => {
      currentSession = session;
      renderApp(session);
    });

    renderApp(null);
  } catch (error) {
    renderAuth("login");
    showToast(error.message || "Application initialization failed.");
  }
}

initApp();
