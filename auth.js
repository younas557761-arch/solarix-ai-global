/* SOLARIX AI client authentication.
 * The URL and publishable key are public client configuration.
 * Never put a Supabase secret/service_role key in this file.
 */
const SUPABASE_URL = 'https://wqrtjvqrzgbguqjjnark.supabase.co';
const SUPABASE_PUBLISHABLE_KEY = 'sb_publishable_eRx3vJzx9Doq_jIz4qTGwA_tIbBqUEl';

const authClient = window.supabase.createClient(SUPABASE_URL, SUPABASE_PUBLISHABLE_KEY);

const form = document.querySelector('#auth-form');
const nameField = document.querySelector('#name-field');
const fullNameInput = document.querySelector('#full-name');
const emailInput = document.querySelector('#email');
const passwordInput = document.querySelector('#password');
const submitButton = document.querySelector('#submit-button');
const message = document.querySelector('#auth-message');
const signInTab = document.querySelector('#tab-signin');
const signUpTab = document.querySelector('#tab-signup');
const resetButton = document.querySelector('#reset-password');
const accountPanel = document.querySelector('#auth-account');
const accountEmail = document.querySelector('#account-email');
const signOutButton = document.querySelector('#signout-button');
const year = document.querySelector('#year');

let mode = 'signin';
if (year) year.textContent = new Date().getFullYear();

function showMessage(text, type = '') {
  message.textContent = text;
  message.className = 'auth-message' + (type ? ' ' + type : '');
}

function setMode(nextMode) {
  mode = nextMode;
  const isSignUp = mode === 'signup';
  signInTab.setAttribute('aria-selected', String(!isSignUp));
  signUpTab.setAttribute('aria-selected', String(isSignUp));
  nameField.hidden = !isSignUp;
  fullNameInput.required = isSignUp;
  passwordInput.autocomplete = isSignUp ? 'new-password' : 'current-password';
  submitButton.innerHTML = isSignUp ? 'Create account <span>→</span>' : 'Sign in <span>→</span>';
  resetButton.hidden = isSignUp;
  showMessage('');
}

signInTab.addEventListener('click', () => setMode('signin'));
signUpTab.addEventListener('click', () => setMode('signup'));

form.addEventListener('submit', async (event) => {
  event.preventDefault();
  showMessage('');
  submitButton.disabled = true;
  submitButton.textContent = mode === 'signup' ? 'Creating account…' : 'Signing in…';

  const email = emailInput.value.trim();
  const password = passwordInput.value;

  try {
    if (mode === 'signup') {
      const fullName = fullNameInput.value.trim();
      if (!fullName) throw new Error('Please enter your full name.');
      const { data, error } = await authClient.auth.signUp({
        email,
        password,
        options: {
          data: { full_name: fullName },
          emailRedirectTo: window.location.origin + '/auth.html?confirmed=1'
        }
      });
      if (error) throw error;
      if (data.session) {
        showMessage('Account created and signed in. Your email is registered.', 'success');
      } else {
        showMessage('Registration submitted. Please check your email and confirm your address before signing in.', 'success');
      }
    } else {
      const { error } = await authClient.auth.signInWithPassword({ email, password });
      if (error) throw error;
      showMessage('You are signed in. Client project tools are still under development.', 'success');
    }
  } catch (error) {
    showMessage(error.message || 'Authentication failed. Please try again.', 'error');
  } finally {
    submitButton.disabled = false;
    const isSignUp = mode === 'signup';
    submitButton.innerHTML = isSignUp ? 'Create account <span>→</span>' : 'Sign in <span>→</span>';
  }
});

resetButton.addEventListener('click', async () => {
  const email = emailInput.value.trim();
  if (!email) {
    showMessage('Enter your email address first, then tap Forgot password.', 'error');
    emailInput.focus();
    return;
  }
  resetButton.disabled = true;
  try {
    const { error } = await authClient.auth.resetPasswordForEmail(email, {
      redirectTo: window.location.origin + '/auth.html'
    });
    if (error) throw error;
    showMessage('If this email belongs to an account, a password reset link will be sent.', 'success');
  } catch (error) {
    showMessage(error.message || 'Could not request a password reset.', 'error');
  } finally {
    resetButton.disabled = false;
  }
});

signOutButton.addEventListener('click', async () => {
  const { error } = await authClient.auth.signOut();
  if (error) showMessage(error.message, 'error');
});

function renderSession(session) {
  const signedIn = Boolean(session?.user);
  accountPanel.style.display = signedIn ? 'block' : 'none';
  form.style.display = signedIn ? 'none' : 'grid';
  signInTab.parentElement.style.display = signedIn ? 'none' : 'grid';
  resetButton.style.display = signedIn ? 'none' : 'inline-block';
  if (signedIn) accountEmail.textContent = session.user.email || '';
}

const confirmationReturn = new URLSearchParams(window.location.search).get('confirmed') === '1';

authClient.auth.onAuthStateChange((_event, session) => {
  renderSession(confirmationReturn ? null : session);
});

authClient.auth.getSession().then(async ({ data, error }) => {
  if (error) showMessage(error.message, 'error');
  if (confirmationReturn) {
    await authClient.auth.signOut({ scope: 'local' });
    renderSession(null);
    setMode('signin');
    showMessage('Email confirmed successfully. Please sign in with your email and password.', 'success');
    window.history.replaceState({}, document.title, window.location.pathname);
    return;
  }
  renderSession(data?.session || null);
});
