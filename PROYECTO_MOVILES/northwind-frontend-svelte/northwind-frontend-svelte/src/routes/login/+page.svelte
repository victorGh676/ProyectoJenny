<!-- ARCHIVO: src/routes/login/+page.svelte -->
<script>
  import { goto } from '$app/navigation';
  import { auth } from '$lib/stores/auth.js';
  import { onMount } from 'svelte';
  import { jwtDecode } from 'jwt-decode';

  let email        = $state('');
  let password     = $state('');
  let emailError   = $state('');
  let passwordError = $state('');
  let loginError   = $state('');
  let loading      = $state(false);

  onMount(() => { auth.clear(); });

  function validateEmail(val) {
    return /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(val);
  }

  async function login() {
    if (loading) return;

    emailError    = '';
    passwordError = '';
    loginError    = '';

    if (!email) emailError = 'El correo es obligatorio.';
    else if (!validateEmail(email)) emailError = 'Formato de correo inválido.';
    if (!password) passwordError = 'La contraseña es obligatoria.';
    if (emailError || passwordError) return;

    loading = true;

    try {
      const res  = await fetch('https://localhost:7176/user/Login', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', accept: '*/*' },
        body: JSON.stringify({ email, password }),
      });

      const data = await res.json();

      if (res.ok) {
        if (data.accessToken) {
          const decoded  = jwtDecode(data.accessToken);
          const role     = decoded['http://schemas.microsoft.com/ws/2008/06/identity/claims/role'];
          const userName = decoded['http://schemas.xmlsoap.org/ws/2005/05/identity/claims/name'];
          const fullName = decoded['FullName'];

          auth.login({ token: data.accessToken, role, email: userName, fullName: fullName || '' });

          if (role === 'SuperUser' || role === 'Administrator') goto('/admin/usuarios');
          else if (role === 'Employee') goto('/sales/productos');
          else loginError = 'Rol no permitido.';
        } else {
          loginError = 'Respuesta del servidor inválida.';
        }
      } else {
        loginError = data?.errors?.[0]?.errorMessage
                  ?? data?.detail
                  ?? data?.title
                  ?? 'Error al iniciar sesión.';
      }
    } catch (e) {
      console.error(e);
      loginError = 'Error de conexión con el servidor.';
    } finally {
      loading = false;
    }
  }
</script>

<svelte:head>
  <link rel="preconnect" href="https://fonts.googleapis.com" />
  <link href="https://fonts.googleapis.com/css2?family=Space+Mono:wght@400;700&family=Syne:wght@400;600;700&display=swap" rel="stylesheet" />
</svelte:head>

<div class="page">

  <!-- Panel izquierdo decorativo -->
  <div class="deco">
    <div class="deco-grid"></div>
    <div class="deco-content">
      <div class="logo-mark">N</div>
      <div class="deco-lines">
        <span class="line line-1">Sistema de gestión</span>
        <span class="line line-2">NorthWind ERP</span>
        <span class="line line-3">v2.0 · 2025</span>
      </div>
      <div class="deco-stats">
        <div class="stat"><span class="stat-num">3</span><span class="stat-lbl">Módulos</span></div>
        <div class="stat-divider"></div>
        <div class="stat"><span class="stat-num">∞</span><span class="stat-lbl">Operaciones</span></div>
      </div>
    </div>
    <div class="deco-corner">NORTHWIND</div>
  </div>

  <!-- Panel derecho: formulario -->
  <div class="form-side">
    <div class="form-wrap">

      <div class="form-header">
        <span class="form-tag">// acceso al sistema</span>
        <h1 class="form-title">Iniciar sesión</h1>
      </div>

      <form onsubmit={(e) => { e.preventDefault(); login(); }} autocomplete="off">

        <div class="field">
          <label for="email" class="field-label">Correo electrónico</label>
          <div class="field-wrap" class:has-error={emailError}>
            <svg class="field-icon" width="14" height="14" viewBox="0 0 20 20" fill="currentColor">
              <path d="M2.94 6.412A2 2 0 002 8.05v7.95a2 2 0 002 2h12a2 2 0 002-2V8.05a2 2 0 00-.94-1.638l-6-3.7a2 2 0 00-2.12 0l-6 3.7zm13.06 1.25L10 11.367 4 7.662V8.05l6 3.7 6-3.7v-.388z"/>
            </svg>
            <input bind:value={email} type="email" id="email" placeholder="usuario@empresa.com" />
          </div>
          {#if emailError}<p class="field-err">{emailError}</p>{/if}
        </div>

        <div class="field">
          <label for="password" class="field-label">Contraseña</label>
          <div class="field-wrap" class:has-error={passwordError}>
            <svg class="field-icon" width="14" height="14" viewBox="0 0 20 20" fill="currentColor">
              <path fill-rule="evenodd" d="M10 1a4.5 4.5 0 00-4.5 4.5V9H5a2 2 0 00-2 2v6a2 2 0 002 2h10a2 2 0 002-2v-6a2 2 0 00-2-2h-.5V5.5A4.5 4.5 0 0010 1zm3 8V5.5a3 3 0 10-6 0V9h6z" clip-rule="evenodd"/>
            </svg>
            <input bind:value={password} type="password" id="password" placeholder="••••••••" />
          </div>
          {#if passwordError}<p class="field-err">{passwordError}</p>{/if}
        </div>

        <div class="form-row">
          <label class="check-label">
            <input type="checkbox" /> Recordarme
          </label>
          <a href="/forgot-password" class="link-forgot">¿Olvidaste tu contraseña?</a>
        </div>

        <button type="submit" class="btn-submit" disabled={loading}>
          {#if loading}
            <span class="spinner"></span>
            Verificando...
          {:else}
            Entrar al sistema →
          {/if}
        </button>

        {#if loginError}
          <div class="alert-error">
            <svg width="14" height="14" viewBox="0 0 16 16" fill="none">
              <circle cx="8" cy="8" r="7" stroke="currentColor" stroke-width="1.5"/>
              <path d="M8 5v3.5M8 11h.01" stroke="currentColor" stroke-width="1.5" stroke-linecap="round"/>
            </svg>
            {loginError}
          </div>
        {/if}

      </form>

      <div class="divider"><span>¿No tienes cuenta?</span></div>
      <p class="register-link"><a href="/register">Crear una cuenta nueva</a></p>

    </div>
  </div>

</div>

<style>
  *, *::before, *::after { box-sizing: border-box; margin: 0; padding: 0; }

  .page {
    display: flex;
    width: 100vw;
    height: 100vh;
    font-family: 'Syne', sans-serif;
    background: #0d0d0d;
  }

  .deco {
    width: 42%;
    position: relative;
    background: #0d0d0d;
    border-right: 1px solid #1f1f1f;
    overflow: hidden;
    display: flex;
    flex-direction: column;
    justify-content: flex-end;
    padding: 48px;
  }

  .deco-grid {
    position: absolute;
    inset: 0;
    background-image:
      linear-gradient(rgba(255,255,255,0.03) 1px, transparent 1px),
      linear-gradient(90deg, rgba(255,255,255,0.03) 1px, transparent 1px);
    background-size: 40px 40px;
  }

  .deco-content { position: relative; z-index: 1; }

  .logo-mark {
    width: 64px; height: 64px;
    background: #e8ff47;
    color: #0d0d0d;
    font-family: 'Space Mono', monospace;
    font-size: 32px;
    font-weight: 700;
    display: flex; align-items: center; justify-content: center;
    margin-bottom: 40px;
  }

  .deco-lines { display: flex; flex-direction: column; gap: 4px; margin-bottom: 40px; }
  .line { font-family: 'Space Mono', monospace; }
  .line-1 { font-size: 11px; color: #555; letter-spacing: 1px; text-transform: uppercase; }
  .line-2 { font-size: 22px; color: #fff; font-weight: 700; }
  .line-3 { font-size: 11px; color: #e8ff47; }

  .deco-stats { display: flex; align-items: center; gap: 24px; }
  .stat { display: flex; flex-direction: column; gap: 2px; }
  .stat-num { font-family: 'Space Mono', monospace; font-size: 28px; color: #fff; font-weight: 700; }
  .stat-lbl { font-size: 11px; color: #555; text-transform: uppercase; letter-spacing: 1px; }
  .stat-divider { width: 1px; height: 40px; background: #222; }

  .deco-corner {
    position: absolute;
    top: 40px; right: -30px;
    font-family: 'Space Mono', monospace;
    font-size: 11px;
    letter-spacing: 4px;
    color: #222;
    transform: rotate(90deg);
    text-transform: uppercase;
  }

  .form-side {
    flex: 1;
    background: #f5f3ee;
    display: flex;
    align-items: center;
    justify-content: center;
    padding: 48px 40px;
    overflow-y: auto;
  }

  .form-wrap { width: 100%; max-width: 360px; }

  .form-header { margin-bottom: 32px; }
  .form-tag {
    font-family: 'Space Mono', monospace;
    font-size: 11px;
    color: #999;
    display: block;
    margin-bottom: 8px;
  }
  .form-title { font-size: 28px; font-weight: 700; color: #0d0d0d; line-height: 1.1; }

  .field { margin-bottom: 18px; }
  .field-label {
    display: block;
    font-size: 11px;
    font-weight: 600;
    letter-spacing: 1px;
    text-transform: uppercase;
    color: #666;
    margin-bottom: 6px;
  }

  .field-wrap {
    position: relative;
    border: 1.5px solid #ddd;
    background: #fff;
    transition: border-color 0.15s;
  }
  .field-wrap:focus-within { border-color: #0d0d0d; }
  .field-wrap.has-error { border-color: #c0392b; }

  .field-icon {
    position: absolute;
    left: 13px; top: 50%;
    transform: translateY(-50%);
    color: #bbb;
    pointer-events: none;
  }

  input[type="email"],
  input[type="password"] {
    width: 100%;
    height: 46px;
    border: none;
    background: transparent;
    font-family: 'Syne', sans-serif;
    font-size: 14px;
    color: #0d0d0d;
    padding: 0 14px 0 38px;
    outline: none;
  }
  input::placeholder { color: #bbb; }

  .field-err {
    font-size: 12px;
    color: #c0392b;
    margin-top: 5px;
    font-family: 'Space Mono', monospace;
  }

  .form-row {
    display: flex; align-items: center; justify-content: space-between;
    margin-bottom: 24px;
    margin-top: 4px;
  }
  .check-label { display: flex; align-items: center; gap: 7px; font-size: 12px; color: #666; cursor: pointer; }
  .check-label input { accent-color: #0d0d0d; }
  .link-forgot { font-size: 12px; color: #0d0d0d; text-decoration: underline; }

  .btn-submit {
    width: 100%;
    height: 50px;
    background: #0d0d0d;
    color: #e8ff47;
    border: none;
    font-family: 'Space Mono', monospace;
    font-size: 13px;
    font-weight: 700;
    letter-spacing: 1px;
    cursor: pointer;
    display: flex; align-items: center; justify-content: center; gap: 8px;
    transition: background 0.15s, transform 0.1s;
    text-transform: uppercase;
  }
  .btn-submit:hover:not(:disabled) { background: #1a1a1a; transform: translateY(-1px); }
  .btn-submit:disabled { opacity: 0.6; cursor: not-allowed; }

  .spinner {
    width: 14px; height: 14px;
    border: 2px solid rgba(232,255,71,0.3);
    border-top-color: #e8ff47;
    border-radius: 50%;
    animation: spin 0.7s linear infinite;
  }
  @keyframes spin { to { transform: rotate(360deg); } }

  .alert-error {
    display: flex; align-items: flex-start; gap: 8px;
    font-size: 12px;
    color: #c0392b;
    background: #fff0ee;
    border-left: 3px solid #c0392b;
    padding: 10px 12px;
    margin-top: 12px;
    font-family: 'Space Mono', monospace;
    animation: fadeIn 0.2s ease;
  }
  @keyframes fadeIn {
    from { opacity: 0; transform: translateY(-4px); }
    to   { opacity: 1; transform: translateY(0); }
  }

  .divider {
    display: flex; align-items: center; gap: 12px;
    margin: 24px 0 16px;
  }
  .divider::before, .divider::after { content: ''; flex: 1; height: 1px; background: #ddd; }
  .divider span { font-size: 11px; color: #999; white-space: nowrap; }

  .register-link { text-align: center; font-size: 13px; }
  .register-link a { color: #0d0d0d; font-weight: 700; text-decoration: underline; }

  @media (max-width: 640px) {
    .deco { display: none; }
    .form-side { padding: 36px 24px; }
  }
</style>