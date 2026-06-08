<!-- ARCHIVO: src/routes/register/+page.svelte -->
<script>
  import { goto } from '$app/navigation';

  // ── Estado ────────────────────────────────────────────────────
  let firstName       = $state('');
  let lastName        = $state('');
  let email           = $state('');
  let password        = $state('');
  let confirmPassword = $state('');
  let cedula          = $state('');

  let firstNameError       = $state('');
  let lastNameError        = $state('');
  let emailError           = $state('');
  let passwordError        = $state('');
  let confirmPasswordError = $state('');
  let cedulaError          = $state('');
  let registerError        = $state('');

  let loading   = $state(false);
  let showModal = $state(false);

  // ── Validaciones ──────────────────────────────────────────────
  function validateName() {
    firstName = firstName.replace(/[^a-zA-ZáéíóúÁÉÍÓÚñÑ\s]/g, '');
    if (!firstName.trim())                                    firstNameError = 'El nombre es obligatorio.';
    else if (!/^[a-zA-ZáéíóúÁÉÍÓÚñÑ\s]+$/.test(firstName.trim())) firstNameError = 'Solo letras.';
    else firstNameError = '';
  }

  function validateLastName() {
    lastName = lastName.replace(/[^a-zA-ZáéíóúÁÉÍÓÚñÑ\s]/g, '');
    if (!lastName.trim())                                    lastNameError = 'El apellido es obligatorio.';
    else if (!/^[a-zA-ZáéíóúÁÉÍÓÚñÑ\s]+$/.test(lastName.trim())) lastNameError = 'Solo letras.';
    else lastNameError = '';
  }

  function validateEmailField() {
    if (!email.trim())                            emailError = 'El correo es obligatorio.';
    else if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) emailError = 'Ingresa un correo válido.';
    else emailError = '';
  }

  function formatCedula() {
    cedula = cedula.replace(/[^0-9]/g, '').slice(0, 10);
    if (cedula.length <= 10) cedulaError = '';
  }

  function validateCedula() {
    if (!cedula)               { cedulaError = 'La cédula es obligatoria.'; return false; }
    if (cedula.length !== 10)  { cedulaError = 'Debe tener exactamente 10 dígitos.'; return false; }
    const digitos = cedula.split('').map(Number);
    const verificador = digitos.pop();
    let suma = 0;
    for (let i = 0; i < digitos.length; i++) {
      let valor = digitos[i];
      if (i % 2 === 0) { valor *= 2; if (valor > 9) valor -= 9; }
      suma += valor;
    }
    const calculado = (10 - (suma % 10)) % 10;
    if (calculado !== verificador) { cedulaError = 'Cédula inválida, debe ser ecuatoriana.'; return false; }
    cedulaError = '';
    return true;
  }

  function validatePassword() {
    const p = password;
    if (!p) {
      passwordError = 'La contraseña es obligatoria.';
    } else if (!(/[A-Z]/.test(p) && /[a-z]/.test(p) && /\d/.test(p) && /[!@#$%^&*()_+\-=\[\]{};':"\\|,.<>\/?]/.test(p) && p.length >= 8)) {
      passwordError = 'Mín. 8 caracteres, mayúscula, minúscula, número y símbolo.';
    } else {
      passwordError = '';
    }
    if (confirmPassword) validateConfirmPassword();
  }

  function validateConfirmPassword() {
    if (!confirmPassword)          confirmPasswordError = 'Debes confirmar la contraseña.';
    else if (password !== confirmPassword) confirmPasswordError = 'Las contraseñas no coinciden.';
    else confirmPasswordError = '';
  }

  function limpiarErrores() {
    firstNameError = ''; lastNameError = ''; emailError = '';
    passwordError = ''; confirmPasswordError = ''; cedulaError = ''; registerError = '';
  }

  function redirectToLogin() {
    showModal = false;
    setTimeout(() => goto('/login'), 300);
  }

  // ── Submit ────────────────────────────────────────────────────
  async function register() {
    limpiarErrores();
    validateName(); validateLastName(); validateEmailField();
    validateCedula(); validatePassword(); validateConfirmPassword();

    if (firstNameError || lastNameError || emailError || cedulaError || passwordError || confirmPasswordError) return;

    loading = true;
    try {
      const res = await fetch('https://localhost:7176/user/Register', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', accept: '*/*' },
        body: JSON.stringify({
          email:     email.toLowerCase().trim(),
          password,
          firstName: firstName.trim(),
          lastName:  lastName.trim(),
          cedula,
        }),
      });

      if (res.ok) {
        firstName = ''; lastName = ''; email = '';
        password = ''; confirmPassword = ''; cedula = '';
        showModal = true;
      } else {
        const data = await res.json();
        if (data.errors && Array.isArray(data.errors)) {
          let mapeado = false;
          data.errors.forEach(err => {
            const prop = (err.propertyName || '').toLowerCase();
            const msg  = err.errorMessage;
            if      (prop.includes('cedula'))    { cedulaError    = msg; mapeado = true; }
            else if (prop.includes('firstname')) { firstNameError = msg; mapeado = true; }
            else if (prop.includes('lastname'))  { lastNameError  = msg; mapeado = true; }
            else if (prop.includes('email'))     { emailError     = msg; mapeado = true; }
            else if (prop.includes('password'))  { passwordError  = msg; mapeado = true; }
          });
          if (!mapeado && data.errors.length > 0)
            registerError = data.errors[0].errorMessage || 'Error en la validación de datos.';
        } else {
          registerError = data.detail || data.message || 'Ocurrió un error al registrar.';
        }
      }
    } catch {
      registerError = 'No se pudo conectar con el servidor.';
    } finally {
      loading = false;
    }
  }
</script>

<svelte:head>
  <link rel="preconnect" href="https://fonts.googleapis.com" />
  <link href="https://fonts.googleapis.com/css2?family=Space+Mono:wght@400;700&family=Syne:wght@400;600;700&display=swap" rel="stylesheet" />
</svelte:head>

<!-- ── Modal éxito ── -->
{#if showModal}
  <div class="modal-overlay">
    <div class="success-modal">
      <div class="success-icon">✔</div>
      <h3 class="success-title">¡Registro exitoso!</h3>
      <p class="success-text">Tu cuenta ha sido creada correctamente. Serás redirigido al login.</p>
      <button class="success-btn" onclick={redirectToLogin}>Ir al login →</button>
    </div>
  </div>
{/if}

<div class="page">

  <!-- Panel izquierdo decorativo -->
  <div class="deco">
    <div class="deco-grid"></div>
    <div class="deco-content">
      <div class="logo-mark">N</div>
      <div class="deco-lines">
        <span class="line line-1">Nuevo usuario</span>
        <span class="line line-2">Crear cuenta</span>
        <span class="line line-3">NorthWind ERP · 2025</span>
      </div>
      <div class="deco-steps">
        <div class="step"><span class="step-num">01</span><span class="step-lbl">Completa tus datos</span></div>
        <div class="step"><span class="step-num">02</span><span class="step-lbl">Crea tu contraseña</span></div>
        <div class="step"><span class="step-num">03</span><span class="step-lbl">Accede al sistema</span></div>
      </div>
    </div>
    <div class="deco-corner">NORTHWIND</div>
  </div>

  <!-- Panel derecho: formulario -->
  <div class="form-side">
    <div class="form-wrap">

      <div class="form-header">
        <span class="form-tag">// registro de cuenta</span>
        <h1 class="form-title">Crear cuenta</h1>
      </div>

      {#if registerError}
        <div class="alert-error">
          <svg width="14" height="14" viewBox="0 0 16 16" fill="none">
            <circle cx="8" cy="8" r="7" stroke="currentColor" stroke-width="1.5"/>
            <path d="M8 5v3.5M8 11h.01" stroke="currentColor" stroke-width="1.5" stroke-linecap="round"/>
          </svg>
          {registerError}
        </div>
      {/if}

      <form onsubmit={(e) => { e.preventDefault(); register(); }} autocomplete="off" novalidate>

        <!-- Nombre + Apellido -->
        <div class="row-fields">

          <div class="field">
            <label for="firstName">Nombre</label>
            <div class="field-wrap" class:has-error={firstNameError}>
              <svg class="field-icon" width="14" height="14" viewBox="0 0 20 20" fill="currentColor">
                <path d="M10 9a3 3 0 100-6 3 3 0 000 6zm-7 9a7 7 0 1114 0H3z"/>
              </svg>
              <input
                bind:value={firstName} id="firstName" type="text"
                placeholder="Juan" class:error={firstNameError}
                oninput={validateName}
              />
            </div>
            {#if firstNameError}<p class="field-err">{firstNameError}</p>{/if}
          </div>

          <div class="field">
            <label for="lastName">Apellido</label>
            <div class="field-wrap" class:has-error={lastNameError}>
              <svg class="field-icon" width="14" height="14" viewBox="0 0 20 20" fill="currentColor">
                <path d="M10 9a3 3 0 100-6 3 3 0 000 6zm-7 9a7 7 0 1114 0H3z"/>
              </svg>
              <input
                bind:value={lastName} id="lastName" type="text"
                placeholder="Pérez" class:error={lastNameError}
                oninput={validateLastName}
              />
            </div>
            {#if lastNameError}<p class="field-err">{lastNameError}</p>{/if}
          </div>

        </div>

        <!-- Email -->
        <div class="field">
          <label for="email">Correo electrónico</label>
          <div class="field-wrap" class:has-error={emailError}>
            <svg class="field-icon" width="14" height="14" viewBox="0 0 20 20" fill="currentColor">
              <path d="M2.94 6.412A2 2 0 002 8.05v7.95a2 2 0 002 2h12a2 2 0 002-2V8.05a2 2 0 00-.94-1.638l-6-3.7a2 2 0 00-2.12 0l-6 3.7zm13.06 1.25L10 11.367 4 7.662V8.05l6 3.7 6-3.7v-.388z"/>
            </svg>
            <input
              bind:value={email} id="email" type="email"
              placeholder="correo@ejemplo.com" class:error={emailError}
              onblur={validateEmailField}
            />
          </div>
          {#if emailError}<p class="field-err">{emailError}</p>{/if}
        </div>

        <!-- Cédula -->
        <div class="field">
          <label for="cedula">Cédula</label>
          <div class="field-wrap" class:has-error={cedulaError}>
            <svg class="field-icon" width="14" height="14" viewBox="0 0 20 20" fill="currentColor">
              <path fill-rule="evenodd" d="M4 4a2 2 0 012-2h8a2 2 0 012 2v12a2 2 0 01-2 2H6a2 2 0 01-2-2V4zm3 1h6v1H7V5zm0 3h6v1H7V8zm0 3h4v1H7v-1z" clip-rule="evenodd"/>
            </svg>
            <input
              bind:value={cedula} id="cedula" type="text"
              placeholder="1234567890" maxlength="10" class:error={cedulaError}
              oninput={formatCedula} onblur={validateCedula}
            />
          </div>
          {#if cedulaError}<p class="field-err">{cedulaError}</p>{/if}
        </div>

        <!-- Contraseña -->
        <div class="field">
          <label for="password">Contraseña</label>
          <div class="field-wrap" class:has-error={passwordError}>
            <svg class="field-icon" width="14" height="14" viewBox="0 0 20 20" fill="currentColor">
              <path fill-rule="evenodd" d="M10 1a4.5 4.5 0 00-4.5 4.5V9H5a2 2 0 00-2 2v6a2 2 0 002 2h10a2 2 0 002-2v-6a2 2 0 00-2-2h-.5V5.5A4.5 4.5 0 0010 1zm3 8V5.5a3 3 0 10-6 0V9h6z" clip-rule="evenodd"/>
            </svg>
            <input
              bind:value={password} id="password" type="password"
              placeholder="Mín. 8 caracteres" class:error={passwordError}
              oninput={validatePassword}
            />
          </div>
          {#if passwordError}
            <p class="field-err">{passwordError}</p>
          {:else}
            <p class="field-hint">Mayúscula, minúscula, número y símbolo requeridos.</p>
          {/if}
        </div>

        <!-- Confirmar contraseña -->
        <div class="field">
          <label for="confirmPassword">Confirmar contraseña</label>
          <div class="field-wrap" class:has-error={confirmPasswordError}>
            <svg class="field-icon" width="14" height="14" viewBox="0 0 20 20" fill="currentColor">
              <path fill-rule="evenodd" d="M10 1a4.5 4.5 0 00-4.5 4.5V9H5a2 2 0 00-2 2v6a2 2 0 002 2h10a2 2 0 002-2v-6a2 2 0 00-2-2h-.5V5.5A4.5 4.5 0 0010 1zm3 8V5.5a3 3 0 10-6 0V9h6z" clip-rule="evenodd"/>
            </svg>
            <input
              bind:value={confirmPassword} id="confirmPassword" type="password"
              placeholder="Repite tu contraseña" class:error={confirmPasswordError}
              oninput={validateConfirmPassword}
            />
          </div>
          {#if confirmPasswordError}<p class="field-err">{confirmPasswordError}</p>{/if}
        </div>

        <button type="submit" class="btn-submit" disabled={loading}>
          {#if loading}
            <span class="spinner"></span> Registrando...
          {:else}
            Crear cuenta →
          {/if}
        </button>

      </form>

      <div class="divider"><span>¿Ya tienes cuenta?</span></div>
      <p class="login-link"><a href="/login">Iniciar sesión</a></p>

    </div>
  </div>

</div>

<style>
  *, *::before, *::after { box-sizing: border-box; margin: 0; padding: 0; }

  .page {
    display: flex; width: 100vw; height: 100vh;
    font-family: 'Syne', sans-serif; background: #0d0d0d;
  }

  /* ── Panel izquierdo ── */
  .deco {
    width: 42%; position: relative;
    background: #0d0d0d; border-right: 1px solid #1f1f1f;
    overflow: hidden; display: flex; flex-direction: column;
    justify-content: flex-end; padding: 48px;
  }
  .deco-grid {
    position: absolute; inset: 0;
    background-image:
      linear-gradient(rgba(255,255,255,0.03) 1px, transparent 1px),
      linear-gradient(90deg, rgba(255,255,255,0.03) 1px, transparent 1px);
    background-size: 40px 40px;
  }
  .deco-content { position: relative; z-index: 1; }
  .logo-mark {
    width: 64px; height: 64px; background: #e8ff47; color: #0d0d0d;
    font-family: 'Space Mono', monospace; font-size: 32px; font-weight: 700;
    display: flex; align-items: center; justify-content: center; margin-bottom: 40px;
  }
  .deco-lines { display: flex; flex-direction: column; gap: 4px; margin-bottom: 36px; }
  .line { font-family: 'Space Mono', monospace; }
  .line-1 { font-size: 11px; color: #555; letter-spacing: 1px; text-transform: uppercase; }
  .line-2 { font-size: 22px; color: #fff; font-weight: 700; }
  .line-3 { font-size: 11px; color: #e8ff47; }

  .deco-steps { display: flex; flex-direction: column; gap: 14px; }
  .step { display: flex; align-items: center; gap: 14px; }
  .step-num {
    font-family: 'Space Mono', monospace; font-size: 11px; font-weight: 700;
    color: #e8ff47; background: rgba(232,255,71,0.08);
    border: 1px solid rgba(232,255,71,0.2);
    width: 32px; height: 32px; display: flex; align-items: center; justify-content: center;
    flex-shrink: 0;
  }
  .step-lbl { font-size: 13px; color: #666; }

  .deco-corner {
    position: absolute; top: 40px; right: -30px;
    font-family: 'Space Mono', monospace; font-size: 11px;
    letter-spacing: 4px; color: #222; transform: rotate(90deg); text-transform: uppercase;
  }

  /* ── Panel derecho ── */
  .form-side {
    flex: 1; background: #f5f3ee;
    display: flex; align-items: flex-start; justify-content: center;
    padding: 48px 40px; overflow-y: auto;
  }
  .form-wrap { width: 100%; max-width: 400px; padding-top: 8px; }

  .form-header { margin-bottom: 28px; }
  .form-tag {
    font-family: 'Space Mono', monospace; font-size: 11px;
    color: #999; display: block; margin-bottom: 8px;
  }
  .form-title { font-size: 28px; font-weight: 700; color: #0d0d0d; line-height: 1.1; }

  /* Error global */
  .alert-error {
    display: flex; align-items: center; gap: 8px;
    font-size: 13px; color: #c0392b;
    background: #fff0ee; border-left: 3px solid #c0392b;
    padding: 10px 12px; margin-bottom: 20px;
    font-family: 'Space Mono', monospace;
  }

  /* Dos columnas */
  .row-fields { display: grid; grid-template-columns: 1fr 1fr; gap: 12px; }

  /* Campos */
  .field { margin-bottom: 14px; }
  .field label {
    display: block; font-size: 11px; font-weight: 600;
    letter-spacing: 1px; text-transform: uppercase; color: #666; margin-bottom: 5px;
  }
  .field-wrap {
    position: relative; border: 1.5px solid #ddd;
    background: #fff; transition: border-color 0.15s;
  }
  .field-wrap:focus-within { border-color: #0d0d0d; }
  .field-wrap.has-error    { border-color: #c0392b; }

  .field-icon {
    position: absolute; left: 12px; top: 50%;
    transform: translateY(-50%); color: #bbb; pointer-events: none;
  }

  input[type="text"],
  input[type="email"],
  input[type="password"] {
    width: 100%; height: 44px; border: none; background: transparent;
    font-family: 'Syne', sans-serif; font-size: 14px; color: #0d0d0d;
    padding: 0 12px 0 36px; outline: none;
  }
  input::placeholder { color: #bbb; }

  .field-err  { font-size: 11.5px; color: #c0392b; margin-top: 4px; font-family: 'Space Mono', monospace; }
  .field-hint { font-size: 11.5px; color: #999; margin-top: 4px; }

  /* Botón submit */
  .btn-submit {
    width: 100%; height: 50px; background: #0d0d0d; color: #e8ff47;
    border: none; font-family: 'Space Mono', monospace; font-size: 13px;
    font-weight: 700; letter-spacing: 1px; cursor: pointer;
    display: flex; align-items: center; justify-content: center; gap: 8px;
    text-transform: uppercase; transition: background 0.15s, transform 0.1s;
    margin-top: 6px;
  }
  .btn-submit:hover:not(:disabled) { background: #1a1a1a; transform: translateY(-1px); }
  .btn-submit:disabled { opacity: 0.5; cursor: not-allowed; }

  .spinner {
    width: 14px; height: 14px;
    border: 2px solid rgba(232,255,71,0.3);
    border-top-color: #e8ff47;
    border-radius: 50%; animation: spin 0.7s linear infinite;
  }
  @keyframes spin { to { transform: rotate(360deg); } }

  /* Divider */
  .divider { display: flex; align-items: center; gap: 12px; margin: 22px 0 14px; }
  .divider::before, .divider::after { content: ''; flex: 1; height: 1px; background: #ddd; }
  .divider span { font-size: 11px; color: #999; white-space: nowrap; }

  .login-link { text-align: center; font-size: 13px; }
  .login-link a { color: #0d0d0d; font-weight: 700; text-decoration: underline; }

  /* ── Modal éxito ── */
  .modal-overlay {
    position: fixed; inset: 0; background: rgba(0,0,0,0.6);
    display: flex; align-items: center; justify-content: center; z-index: 999;
    backdrop-filter: blur(4px);
  }
  .success-modal {
    background: #fff; max-width: 360px; width: 90%;
    padding: 40px 36px; text-align: center;
  }
  .success-icon {
    width: 60px; height: 60px; background: #27ae60; color: #fff;
    font-size: 24px; font-weight: 700;
    display: flex; align-items: center; justify-content: center;
    margin: 0 auto 20px;
    font-family: 'Space Mono', monospace;
  }
  .success-title {
    font-size: 22px; font-weight: 700; color: #0d0d0d;
    margin-bottom: 10px;
  }
  .success-text {
    font-size: 14px; color: #666; line-height: 1.6; margin-bottom: 24px;
  }
  .success-btn {
    width: 100%; height: 46px; background: #0d0d0d; color: #e8ff47;
    border: none; font-family: 'Space Mono', monospace; font-size: 13px;
    font-weight: 700; letter-spacing: 1px; cursor: pointer; text-transform: uppercase;
    transition: background 0.15s;
  }
  .success-btn:hover { background: #1a1a1a; }

  /* Responsive */
  @media (max-width: 640px) {
    .deco { display: none; }
    .form-side { padding: 36px 24px; }
    .row-fields { grid-template-columns: 1fr; }
  }
</style>