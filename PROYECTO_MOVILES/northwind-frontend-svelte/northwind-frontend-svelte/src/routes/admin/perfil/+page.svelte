<script>
  import { onMount } from 'svelte';

  const ApiBaseUrl = 'https://localhost:7176';

  // ─── ESTADO (Svelte 5 Runes) ──────────────────────────────────────────────
  let userData = $state({
    id: "",
    email: "",
    firstName: "",
    lastName: "",
    cedula: "",
    role: ""
  });

  let formData = $state({
    email: "",
    firstName: "",
    lastName: "",
    cedula: "",
    newPassword: ""
  });

  // Runa derivada para saber si es la cuenta root/admin
  let isMainAdmin = $derived(userData.email === 'admin@gmail.com');

  let fieldErrors = $state({}); // Estado para manejar los errores de cada input
  let editMode = $state(false);
  let loadingInitial = $state(true);
  let loadingSave = $state(false);
  
  let successMessage = $state("");
  let errorMessage = $state("");

  // ─── CICLO DE VIDA ────────────────────────────────────────────────────────
  onMount(async () => {
    await obtenerDatosUsuario();
  });

  // ─── VALIDACIONES ─────────────────────────────────────────────────────────
  // Función para validar el formato estricto del correo electrónico
  function esCorreoValido(correo) {
    const regex = /^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$/;
    return regex.test(correo);
  }

  // ─── MANEJADORES DE INPUTS ESTRICTOS ──────────────────────────────────────
  function handleInputEmail(e) {
    // Elimina cualquier espacio en blanco (\s)
    const limpio = e.target.value.replace(/\s/g, '');
    formData.email = limpio;
    e.target.value = limpio; // Fuerza la actualización visual en el DOM
    fieldErrors.Email = null;
  }

  function handleInputCedula(e) {
    // Reemplaza todo lo que no sea un dígito (\D) por vacío (bloquea la 'e', espacios, etc)
    const limpio = e.target.value.replace(/\D/g, '').substring(0, 10);
    formData.cedula = limpio;
    e.target.value = limpio; // Fuerza la actualización visual en el DOM
    fieldErrors.Cedula = null;
  }

  function handleInputName(e, campo) {
    // Permite solo letras (incluyendo tildes y ñ), eliminando números, espacios y símbolos
    let limpio = e.target.value.replace(/[^A-Za-zÑñÁÉÍÓÚáéíóú]/g, '');
    // Convierte a mayúsculas y limita a 30 caracteres
    limpio = limpio.toUpperCase().substring(0, 30);
    formData[campo] = limpio;
    e.target.value = limpio; // Fuerza la actualización visual en el DOM
    
    if (campo === 'firstName') fieldErrors.FirstName = null;
    if (campo === 'lastName') fieldErrors.LastName = null;
  }

  // ─── MÉTODOS ──────────────────────────────────────────────────────────────
  function volverAtras() {
    window.history.back();
  }

  async function obtenerDatosUsuario() {
    loadingInitial = true;
    try {
      const token = localStorage.getItem("token");
      if (!token) throw new Error("No hay sesión activa.");

      // Decodificar JWT
      const base64Url = token.split('.')[1];
      const base64 = base64Url.replace(/-/g, '+').replace(/_/g, '/');
      const jsonPayload = decodeURIComponent(window.atob(base64).split('').map(c => 
        '%' + ('00' + c.charCodeAt(0).toString(16)).slice(-2)
      ).join(''));
      
      const claims = JSON.parse(jsonPayload);
      
      const userId = claims["http://schemas.xmlsoap.org/ws/2005/05/identity/claims/nameidentifier"] 
                  || claims["nameid"] 
                  || claims["sub"];

      if (!userId) throw new Error("No se pudo identificar el usuario.");

      const response = await fetch(`${ApiBaseUrl}/api/users/${userId}`, {
        headers: { 
          'accept': '*/*', 
          'Authorization': `Bearer ${token}` 
        }
      });

      if (!response.ok) throw new Error("Error al obtener datos del servidor.");

      const data = await response.json();

      if (data.success && data.user) {
        userData = {
          id: data.user.id,
          email: data.user.email,
          firstName: data.user.firstName,
          lastName: data.user.lastName,
          cedula: data.user.cedula,
          role: data.user.role
        };
        
        // Actualizar localStorage
        localStorage.setItem("firstName", data.user.firstName);
        localStorage.setItem("lastName", data.user.lastName);
        localStorage.setItem("email", data.user.email);
        localStorage.setItem("fullName", `${data.user.firstName} ${data.user.lastName}`);
      }

    } catch (error) {
      console.error(error);
      errorMessage = "No se pudo cargar la información del perfil.";
    } finally {
      loadingInitial = false;
    }
  }

  function activarEdicion() {
    editMode = true;
    successMessage = "";
    errorMessage = "";
    fieldErrors = {}; // Limpiar errores al abrir
    formData = {
      email: userData.email,
      firstName: userData.firstName,
      lastName: userData.lastName,
      cedula: userData.cedula,
      newPassword: ""
    };
  }

  function cancelarEdicion() {
    editMode = false;
    errorMessage = "";
    fieldErrors = {}; // Limpiar errores al cancelar
    formData.newPassword = "";
  }

  async function actualizarPerfil() {
    loadingSave = true;
    errorMessage = "";
    successMessage = "";
    fieldErrors = {}; // Limpiar estado previo de errores

    // Validación manual del correo antes de enviarlo
    if (!esCorreoValido(formData.email)) {
      fieldErrors.Email = "Por favor, ingresa un correo electrónico válido (ej: usuario@dominio.com).";
      errorMessage = "Corrige los errores en el formulario.";
      loadingSave = false;
      window.scrollTo({ top: 0, behavior: "smooth" });
      return; 
    }

    try {
      const token = localStorage.getItem("token");
      
      // Crear objeto FormData para el backend (.NET [FromForm])
      const dataToSend = new FormData();
      
      dataToSend.append('currentEmail', userData.email); 
      dataToSend.append('email', formData.email);
      dataToSend.append('firstName', formData.firstName);
      dataToSend.append('lastName', formData.lastName);
      dataToSend.append('cedula', formData.cedula);
      
      if (formData.newPassword && formData.newPassword.trim() !== "") {
        // En la contraseña NO bloqueamos espacios porque alguien podría usarlos,
        // pero validamos que no esté vacía
        dataToSend.append('newPassword', formData.newPassword);
      }

      const response = await fetch(`${ApiBaseUrl}/user/UpdateUser`, {
        method: "PUT",
        headers: {
          'Authorization': `Bearer ${token}`
        },
        body: dataToSend
      });

      if (response.ok) {
        successMessage = "Perfil actualizado correctamente.";
        
        // Actualizar vista local
        userData.email = formData.email;
        userData.firstName = formData.firstName;
        userData.lastName = formData.lastName;
        userData.cedula = formData.cedula;
        
        // Refrescar el localStorage
        localStorage.setItem("firstName", formData.firstName);
        localStorage.setItem("lastName", formData.lastName);
        localStorage.setItem("email", formData.email);
        localStorage.setItem("cedula", formData.cedula);
        localStorage.setItem("fullName", `${formData.firstName} ${formData.lastName}`);

        editMode = false;
        window.scrollTo({ top: 0, behavior: "smooth" });
      } else {
        const text = await response.text();
        try {
            const errData = JSON.parse(text);
            
            // Asignar los errores a cada campo
            if (errData.errors && Array.isArray(errData.errors)) {
                let errObj = {};
                errData.errors.forEach(e => {
                    errObj[e.propertyName] = e.errorMessage; 
                });
                fieldErrors = errObj;
                errorMessage = "Por favor, corrige los errores en el formulario.";
            } else {
                errorMessage = errData.message || errData.detail || "Error al actualizar.";
            }
        } catch {
            errorMessage = `Error del servidor: ${text}`;
        }
        window.scrollTo({ top: 0, behavior: "smooth" });
      }
    } catch (error) {
      errorMessage = `Error de conexión: ${error.message}`;
      window.scrollTo({ top: 0, behavior: "smooth" });
    } finally {
      loadingSave = false;
    }
  }
</script>

<div class="page">
  
  <div class="header-action">
    <button class="btn-text-back" onclick={volverAtras}>
      <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><polyline points="15 18 9 12 15 6"/></svg>
      Volver
    </button>
    <h2 class="page-title">Mi Perfil</h2>
  </div>

  {#if loadingInitial}
    <div class="empty-state">
      <div class="mono text-muted">Cargando información del usuario...</div>
    </div>
  {:else}

    {#if successMessage}
      <div class="alert alert-success">
        <span class="bold">✓ Éxito:</span> {successMessage}
      </div>
    {/if}

    {#if errorMessage}
      <div class="alert alert-danger">
        <span class="bold">⚠ Error:</span> {errorMessage}
      </div>
    {/if}

    <div class="card" style="max-width: 800px;">
      <div class="card-head row-between">
        <div>
          <span class="card-head-label">// {editMode ? 'editar información' : 'información personal'}</span>
          <h3 class="card-head-title">{editMode ? 'Configuración de Cuenta' : 'Datos del Usuario'}</h3>
        </div>
        {#if !editMode}
          <button class="btn-sec" onclick={activarEdicion}>Editar Perfil</button>
        {/if}
      </div>
      
      <div class="card-body">
        
        {#if !editMode}
          <div class="profile-info-grid">
            <div class="info-group">
              <label class="mono text-muted">Email</label>
              <div class="info-val bold">{userData.email}</div>
            </div>
            
            <div class="info-group">
              <label class="mono text-muted">Nombre</label>
              <div class="info-val bold">{userData.firstName}</div>
            </div>
            
            <div class="info-group">
              <label class="mono text-muted">Apellido</label>
              <div class="info-val bold">{userData.lastName}</div>
            </div>
            
            <div class="info-group">
              <label class="mono text-muted">Cédula</label>
              <div class="info-val bold">{userData.cedula || '—'}</div>
            </div>
            
            <div class="info-group" style="grid-column: 1 / -1;">
              <label class="mono text-muted">Rol de Acceso</label>
              <div class="badge badge-role mt-5">{userData.role}</div>
            </div>
          </div>

        {:else}
          <form onsubmit={(e) => { e.preventDefault(); actualizarPerfil(); }}>
            <div class="grid" style="grid-template-columns: 1fr 1fr;">
              
              <div class="field">
                <label>Email *</label>
                <input 
                  type="email" 
                  value={formData.email} 
                  oninput={handleInputEmail}
                  class:err={fieldErrors.Email} 
                  required 
                  disabled={isMainAdmin}
                />
                {#if isMainAdmin}
                  <span class="mono text-muted" style="font-size: 10px; margin-top: 2px;">El correo del administrador principal no puede ser modificado.</span>
                {/if}
                {#if fieldErrors.Email}<span class="field-err">⚠ {fieldErrors.Email}</span>{/if}
              </div>
              
              <div class="field">
                <label>Cédula *</label>
                <input 
                  type="text" 
                  inputmode="numeric"
                  maxlength="10"
                  value={formData.cedula} 
                  oninput={handleInputCedula}
                  class:err={fieldErrors.Cedula} 
                  required 
                />
                {#if fieldErrors.Cedula}<span class="field-err">⚠ {fieldErrors.Cedula}</span>{/if}
              </div>

              <div class="field">
                <label>Nombre *</label>
                <input 
                  type="text" 
                  maxlength="30"
                  value={formData.firstName} 
                  oninput={(e) => handleInputName(e, 'firstName')}
                  class:err={fieldErrors.FirstName} 
                  required 
                />
                {#if fieldErrors.FirstName}<span class="field-err">⚠ {fieldErrors.FirstName}</span>{/if}
              </div>

              <div class="field">
                <label>Apellido *</label>
                <input 
                  type="text" 
                  maxlength="30"
                  value={formData.lastName} 
                  oninput={(e) => handleInputName(e, 'lastName')}
                  class:err={fieldErrors.LastName} 
                  required 
                />
                {#if fieldErrors.LastName}<span class="field-err">⚠ {fieldErrors.LastName}</span>{/if}
              </div>
            </div>

            <div class="separator"></div>

            <div>
              <h4 class="bold mb-5" style="font-size: 14px;">Cambio de Contraseña</h4>
              <p class="mono text-muted mb-15" style="font-size: 11px;">Deja este campo vacío si no deseas cambiar tu contraseña.</p>
              
              <div class="field" style="max-width: 50%;">
                <label>Nueva Contraseña</label>
                <input type="password" bind:value={formData.newPassword} class:err={fieldErrors.NewPassword} placeholder="••••••••" />
                {#if fieldErrors.NewPassword}<span class="field-err">⚠ {fieldErrors.NewPassword}</span>{/if}
              </div>
            </div>

            <div class="form-actions mt-30">
              <button type="button" class="btn-sec" onclick={cancelarEdicion} disabled={loadingSave}>
                Cancelar
              </button>
              <button type="submit" class="btn-primary" disabled={loadingSave}>
                {loadingSave ? 'GUARDANDO...' : 'GUARDAR CAMBIOS'}
              </button>
            </div>
          </form>
        {/if}

      </div>
    </div>
  {/if}
</div>

<style>
  /* ── Base ── */
  .page { display: flex; flex-direction: column; gap: 24px; font-family: 'Syne', sans-serif; }
  .header-action { display: flex; flex-direction: column; gap: 10px; align-items: flex-start; }
  .page-title { font-size: 22px; font-weight: 700; color: #0d0d0d; display: flex; align-items: center; gap: 10px; margin: 0; }
  .page-title::before { content: '//'; font-family: 'Space Mono', monospace; color: #e8ff47; background: #0d0d0d; padding: 2px 6px; font-size: 14px; }
  
  .btn-text-back { display: flex; align-items: center; gap: 6px; background: none; border: none; font-family: 'Space Mono', monospace; font-size: 12px; font-weight: 700; color: #666; cursor: pointer; padding: 0; transition: color 0.15s; }
  .btn-text-back:hover { color: #0d0d0d; }

  /* ── Card ── */
  .card { background: #fff; border: 1px solid #e8e3da; }
  .card-head { padding: 18px 22px; border-bottom: 1px solid #e8e3da; background: #0d0d0d; }
  .card-head.row-between { display: flex; align-items: center; justify-content: space-between; }
  .card-head-label { font-family: 'Space Mono', monospace; font-size: 10px; color: #e8ff47; letter-spacing: 1px; display: block; margin-bottom: 2px; }
  .card-head-title { font-size: 14px; font-weight: 700; color: #fff; margin: 0; }
  .card-body { padding: 28px; }

  /* ── Vista Solo Lectura ── */
  .profile-info-grid { display: grid; grid-template-columns: 1fr 1fr; gap: 24px; }
  .info-group { display: flex; flex-direction: column; gap: 4px; }
  .info-val { font-size: 15px; color: #111; border-bottom: 1px solid #eee; padding-bottom: 8px; }

  /* ── Formulario / Inputs ── */
  .grid { display: grid; gap: 20px; }
  .field { display: flex; flex-direction: column; gap: 6px; }
  .field label { font-size: 11px; font-weight: 700; letter-spacing: 1px; text-transform: uppercase; color: #333; }
  .field input { height: 44px; border: 1.5px solid #ddd; background: #fafafa; font-family: 'Syne', sans-serif; font-size: 14px; color: #0d0d0d; padding: 0 14px; outline: none; transition: border-color 0.15s; }
  .field input:focus { border-color: #0d0d0d; background: #fff; }
  .field input.err { border-color: #c0392b; background: #fff5f5; }
  .field input:disabled { background: #e0e0e0; color: #666; cursor: not-allowed; border-color: #ccc; }
  .field-err { color: #c0392b; font-family: 'Space Mono', monospace; font-size: 10px; margin-top: 2px; }

  /* ── Botones ── */
  .btn-primary { background: #0d0d0d; color: #e8ff47; border: none; font-family: 'Space Mono', monospace; font-size: 11px; font-weight: 700; letter-spacing: 1px; padding: 12px 24px; cursor: pointer; text-transform: uppercase; transition: background 0.15s; }
  .btn-primary:hover:not(:disabled) { background: #222; }
  .btn-primary:disabled { opacity: 0.5; cursor: not-allowed; }
  
  .btn-sec { background: #f0ede6; color: #0d0d0d; border: 1px solid #ddd; font-family: 'Space Mono', monospace; font-size: 11px; font-weight: 700; text-transform: uppercase; padding: 12px 24px; cursor: pointer; transition: background 0.15s;}
  .btn-sec:hover { background: #e0d9ce; }

  .form-actions { display: flex; gap: 12px; justify-content: flex-end; border-top: 1px solid #eee; padding-top: 20px; }

  /* ── Utilidades ── */
  .separator { height: 1px; background: #e8e3da; margin: 30px 0; }
  .bold { font-weight: 700; }
  .mono { font-family: 'Space Mono', monospace; font-size: 12px; }
  .text-muted { color: #888; }
  .mt-5 { margin-top: 5px; }
  .mb-5 { margin-bottom: 5px; }
  .mb-15 { margin-bottom: 15px; }
  .mt-30 { margin-top: 30px; }
  .empty-state { padding: 40px; text-align: center; border: 1px dashed #ccc; background: #fafafa; }

  /* ── Alertas ── */
  .alert { padding: 14px 18px; font-family: 'Space Mono', monospace; font-size: 12px; border: 1px solid; display: flex; gap: 10px; align-items: center; }
  .alert-success { background: #e8ff47; color: #0d0d0d; border-color: #0d0d0d; }
  .alert-danger { background: #fff5f5; color: #c0392b; border-color: #c0392b; }

  /* ── Badges ── */
  .badge { display: inline-block; font-family: 'Space Mono', monospace; font-size: 10px; font-weight: 700; letter-spacing: 0.5px; padding: 4px 10px; text-transform: uppercase; }
  .badge-role { background: #0d0d0d; color: #e8ff47; border: 1px solid #0d0d0d; }
</style>