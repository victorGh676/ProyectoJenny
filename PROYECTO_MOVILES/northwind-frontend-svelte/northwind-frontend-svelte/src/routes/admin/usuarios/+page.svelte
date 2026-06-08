<script>
  import { onMount } from 'svelte';

  // ── Estado (Reactividad Svelte 5) ─────────────────────────────
  let currentUserRole = $state('');
  let usuarios = $state([]);
  let loading = $state(false);
  let loadingData = $state(false);

  let paginacion = $state({ 
    pageNumber: 1, 
    pageSize: 10, 
    totalCount: 0, 
    totalPages: 0, 
    hasPreviousPage: false, 
    hasNextPage: false 
  });

  let nuevoUsuario = $state({ firstName: '', lastName: '', cedula: '', email: '', password: '', role: '' });
  let erroresCampos = $state({});

  let usuarioEdit = $state({});
  let erroresCamposEdit = $state({});
  let mostrarPassword = $state(false);
  let mostrarPasswordEdit = $state(false);

  let usuarioAEliminar = $state(null);

  // Modales (visibilidad)
  let modalEditarVisible = $state(false);
  let modalConfirmarVisible = $state(false);

  // ── Computed ($derived) ───────────────────────────────────────
  let esSuperUser     = $derived(currentUserRole === 'SuperUser');
  let esAdministrator = $derived(currentUserRole === 'Administrator' || currentUserRole === 'Admin');

  let usuariosFiltrados = $derived(
    esSuperUser
      ? usuarios.filter(u => u.role !== 'SuperUser')
      : esAdministrator
        ? usuarios.filter(u => u.role === 'Employee')
        : []
  );

  let totalPaginas = $derived(
    paginacion.totalPages || 
    (paginacion.totalCount && paginacion.pageSize ? Math.ceil(paginacion.totalCount / paginacion.pageSize) : 1)
  );

  let paginasVisibles = $derived((() => {
    const range = 2;
    const current = paginacion.pageNumber;
    const total = totalPaginas;
    let start = Math.max(1, current - range);
    let end   = Math.min(total, current + range);
    if (end - start + 1 < 5 && total >= 5) {
      if (start === 1) end = 5;
      else if (end === total) start = total - 4;
    }
    const pages = [];
    for (let i = start; i <= end; i++) pages.push(i);
    return pages;
  })());

  // ── Notificación toast ────────────────────────────────────────
  let toast = $state({ visible: false, mensaje: '', tipo: 'success' });
  function mostrarToast(mensaje, tipo = 'success') {
    toast = { visible: true, mensaje, tipo };
    setTimeout(() => toast = { ...toast, visible: false }, 4000);
  }

  // ── Token ─────────────────────────────────────────────────────
  function obtenerRolDesdeToken() {
    const token = localStorage.getItem('token');
    if (!token) return;
    try {
      const base64Url = token.split('.')[1];
      const base64 = base64Url.replace(/-/g, '+').replace(/_/g, '/');
      const jsonPayload = decodeURIComponent(
        window.atob(base64).split('').map(c => '%' + ('00' + c.charCodeAt(0).toString(16)).slice(-2)).join('')
      );
      const claims = JSON.parse(jsonPayload);
      currentUserRole = claims['http://schemas.microsoft.com/ws/2008/06/identity/claims/role'] || claims['role'] || '';
      
      if (esAdministrator) {
        nuevoUsuario.role = 'Employee';
      }
    } catch(e) { console.error("Error decodificando token", e); }
  }

  // ── Validaciones (migradas desde Vue) ────────────────────────

  // Regex estricto igual al del Vue
  function validarFormatoEmail(email) {
    const re = /^[a-zA-Z0-9._-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,6}$/;
    return re.test(String(email).toLowerCase());
  }

  // Validación centralizada de duplicados (cédula y email) — igual que Vue
  async function verificarExistenciaPrevia(cedula, email, idUsuarioActual = null) {
    const token = localStorage.getItem('token');
    const headers = { 'accept': '*/*', 'Authorization': `Bearer ${token}` };

    // --- A. Validar Cédula ---
    try {
      const resCedula = await fetch(`https://localhost:7176/api/customers/by-cedula/${cedula}`, { headers });
      if (resCedula.ok) {
        const data = await resCedula.json();
        if (!idUsuarioActual || data.id !== idUsuarioActual) {
          return { campo: 'cedula', mensaje: 'Esta cédula ya se encuentra registrada en el sistema.' };
        }
      }
    } catch (e) { /* Ignorar errores de red o 404 */ }

    // --- B. Validar Email ---
    try {
      const resEmail = await fetch(`https://localhost:7176/api/customers/by-email/${email}`, { headers });
      if (resEmail.ok) {
        const data = await resEmail.json();
        if (!idUsuarioActual || data.id !== idUsuarioActual) {
          return { campo: 'email', mensaje: 'Este correo ya está asociado a otro cliente.' };
        }
      }
    } catch (e) { /* Ignorar errores */ }

    return null; // Sin errores
  }

  // Manejo centralizado de errores del backend — igual que Vue
  function manejarErroresBackend(data, esEdicion = false) {
    const setter = esEdicion
      ? (obj) => { erroresCamposEdit = obj; }
      : (obj) => { erroresCampos = obj; };

    const errores = {};

    if (data.errors && Array.isArray(data.errors)) {
      data.errors.forEach(e => {
        let campo = e.propertyName.charAt(0).toLowerCase() + e.propertyName.slice(1);
        if (esEdicion && campo === 'newPassword') campo = 'password';
        errores[campo] = e.errorMessage;
      });
      setter(errores);
      mostrarToast('Por favor corrige los errores resaltados.', 'error');
    } else if (data.detail) {
      mostrarToast(data.detail, 'error');
    } else if (data.message) {
      mostrarToast(data.message, 'error');
    } else {
      mostrarToast('Ocurrió un error inesperado.', 'error');
    }
  }

  // ── Bloqueos de teclado y limpieza de texto ──────────────────

  function soloLetras(e) {
    // Se removió el \s para impedir que se teclee un espacio
    if (!/^[a-zA-ZáéíóúÁÉÍÓÚñÑüÜ]$/.test(e.key)) e.preventDefault();
  }
  
  function soloNumeros(e) {
    if (!/^\d$/.test(e.key)) e.preventDefault();
  }

  // Evita teclear la barra espaciadora
  function bloquearEspacio(e) {
    if (e.key === ' ') e.preventDefault();
  }

  // Elimina espacios si el usuario pega (Ctrl+V) texto con espacios
  function limpiarEspacios(e) {
    e.target.value = e.target.value.replace(/\s/g, '');
    return e.target.value;
  }

  function badgeClass(rol) {
    if (rol === 'SuperUser')     return 'badge-super';
    if (rol === 'Administrator') return 'badge-admin';
    return 'badge-emp';
  }

  // ── API ───────────────────────────────────────────────────────
  async function obtenerUsuarios() {
    loading = true;
    try {
      const token = localStorage.getItem('token');
      const params = new URLSearchParams({ pageNumber: paginacion.pageNumber, pageSize: paginacion.pageSize });
      
      const res = await fetch(`https://localhost:7176/user/GetAllUsers?${params}`, {
        headers: { accept: '*/*', Authorization: `Bearer ${token}` }
      });
      
      if (!res.ok) throw new Error("Error al obtener usuarios");
      const data = await res.json();
      
      paginacion.totalCount = data.totalCount;
      paginacion.totalPages = data.totalPages;
      paginacion.hasPreviousPage = data.hasPreviousPage;
      paginacion.hasNextPage = data.hasNextPage;

      usuarios = data.items.map(u => ({
        id: u.id, 
        cedula: u.cedula, 
        email: u.email,
        firstName: u.firstName, 
        lastName: u.lastName,
        role: u.roles && u.roles.length > 0 ? u.roles[0] : 'Employee'
      }));
    } catch { mostrarToast('Error al cargar usuarios', 'error'); }
    finally { loading = false; }
  }

  async function cambiarPagina(nueva) {
    if (nueva < 1 || nueva > totalPaginas) return;
    paginacion.pageNumber = nueva;
    await obtenerUsuarios();
  }

  async function crearUsuario() {
    if (esAdministrator) nuevoUsuario.role = 'Employee';
    erroresCampos = {};

    // 0. VALIDACIÓN ROL OBLIGATORIO
    if (!nuevoUsuario.role || nuevoUsuario.role.trim() === '') {
      erroresCampos = { ...erroresCampos, role: 'Debes seleccionar un rol.' };
      mostrarToast('Debes seleccionar un rol.', 'error');
      return;
    }

    // 1. VALIDACIÓN FORMATO EMAIL (igual que Vue)
    if (!validarFormatoEmail(nuevoUsuario.email)) {
      erroresCampos = { ...erroresCampos, email: 'El formato del correo electrónico no es válido.' };
      mostrarToast('El correo tiene un formato inválido.', 'error');
      return;
    }

    // 2. VALIDACIÓN EXISTENCIA PREVIA (igual que Vue)
    const errorDuplicado = await verificarExistenciaPrevia(nuevoUsuario.cedula, nuevoUsuario.email);
    if (errorDuplicado) {
      erroresCampos = { ...erroresCampos, [errorDuplicado.campo]: errorDuplicado.mensaje };
      mostrarToast(errorDuplicado.mensaje, 'error');
      return;
    }

    loading = true;
    try {
      const token = localStorage.getItem('token');
      const resReg = await fetch('https://localhost:7176/user/Register', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', accept: '*/*', Authorization: `Bearer ${token}` },
        body: JSON.stringify({ 
          email: nuevoUsuario.email.trim(), 
          password: nuevoUsuario.password, 
          firstName: nuevoUsuario.firstName.trim(), 
          lastName: nuevoUsuario.lastName.trim(), 
          cedula: nuevoUsuario.cedula.trim() 
        })
      });

      if (!resReg.ok) {
        const data = await resReg.json();
        manejarErroresBackend(data, false);
        return;
      }

      const resRole = await fetch('https://localhost:7176/user/ChangeUserRole', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', accept: '*/*', Authorization: `Bearer ${token}` },
        body: JSON.stringify({ email: nuevoUsuario.email.trim(), newRole: nuevoUsuario.role })
      });

      mostrarToast(resRole.ok ? 'Usuario creado exitosamente.' : 'Usuario creado, error al asignar rol.', resRole.ok ? 'success' : 'warning');
      
      nuevoUsuario = { firstName: '', lastName: '', cedula: '', email: '', password: '', role: esAdministrator ? 'Employee' : '' };
      erroresCampos = {};
      await obtenerUsuarios();

    } catch(e) { mostrarToast(e.message || 'Error de conexión', 'error'); }
    finally { loading = false; }
  }

  async function abrirEditar(user) {
    erroresCamposEdit = {};
    loadingData = true;
    modalEditarVisible = true;
    try {
      const token = localStorage.getItem('token');
      const res = await fetch(`https://localhost:7176/api/users/${user.id}`, { headers: { Authorization: `Bearer ${token}` } });
      const data = await res.json();
      
      if (!res.ok || !data.success) { 
        cerrarModal(); 
        mostrarToast(data.message || 'Error al obtener datos', 'error'); 
        return; 
      }
      
      usuarioEdit = { 
        id: data.user.id, 
        firstName: data.user.firstName, 
        lastName: data.user.lastName, 
        cedula: data.user.cedula, 
        email: data.user.email,
        originalEmail: data.user.email, 
        role: data.user.role, 
        originalRole: data.user.role, 
        password: '' 
      };
    } catch { 
      cerrarModal(); 
      mostrarToast('Error de conexión', 'error'); 
    }
    finally { loadingData = false; }
  }

  function cerrarModal() {
    modalEditarVisible = false;
    usuarioEdit = {};
    erroresCamposEdit = {};
  }

  async function actualizarUsuario() {
    if (esAdministrator) usuarioEdit.role = 'Employee';
    erroresCamposEdit = {};

    // 1. VALIDACIÓN FORMATO EMAIL (igual que Vue)
    if (!validarFormatoEmail(usuarioEdit.email)) {
      erroresCamposEdit = { ...erroresCamposEdit, email: 'El formato del correo electrónico no es válido.' };
      mostrarToast('El correo tiene un formato inválido.', 'error');
      return;
    }

    // 2. VALIDACIÓN EXISTENCIA PREVIA ignorando el ID actual (igual que Vue)
    const errorDuplicado = await verificarExistenciaPrevia(usuarioEdit.cedula, usuarioEdit.email, usuarioEdit.id);
    if (errorDuplicado) {
      erroresCamposEdit = { ...erroresCamposEdit, [errorDuplicado.campo]: errorDuplicado.mensaje };
      mostrarToast(errorDuplicado.mensaje, 'error');
      return;
    }

    loading = true;
    try {
      const token = localStorage.getItem('token');
      const formData = new FormData();

      // Nuevo email
      formData.append('email', usuarioEdit.email);
      // Email original para que el backend identifique al usuario (igual que Vue)
      formData.append('currentEmail', usuarioEdit.originalEmail);
      formData.append('firstName', usuarioEdit.firstName);
      formData.append('lastName', usuarioEdit.lastName);
      formData.append('cedula', usuarioEdit.cedula);
      
      if (usuarioEdit.password && usuarioEdit.password.trim() !== '') {
        formData.append('newPassword', usuarioEdit.password);
      }

      const res = await fetch('https://localhost:7176/user/UpdateUser', {
        method: 'PUT',
        // Sin Content-Type: FormData lo pone automáticamente (igual que Vue)
        headers: { accept: '*/*', Authorization: `Bearer ${token}` },
        body: formData
      });

      if (!res.ok) {
        const data = await res.json();
        manejarErroresBackend(data, true);
        return;
      }

      // Cambio de rol: usa el nuevo email (igual que Vue)
      if (esSuperUser && usuarioEdit.role !== usuarioEdit.originalRole) {
        const resRole = await fetch('https://localhost:7176/user/ChangeUserRole', {
          method: 'POST',
          headers: { 'Content-Type': 'application/json', accept: '*/*', Authorization: `Bearer ${token}` },
          body: JSON.stringify({ email: usuarioEdit.email, newRole: usuarioEdit.role })
        });
        if (!resRole.ok) mostrarToast("Datos guardados, pero hubo un error al cambiar el rol.", "warning");
      }

      await obtenerUsuarios();
      mostrarToast('Usuario actualizado exitosamente', 'success');
      cerrarModal();
    } catch(e) { mostrarToast(e.message || 'Error de conexión', 'error'); }
    finally { loading = false; }
  }

  function confirmarEliminacion(user) {
    usuarioAEliminar = user;
    modalConfirmarVisible = true;
  }

  async function eliminarUsuario() {
    if (!usuarioAEliminar) return;
    loading = true;
    try {
      const token = localStorage.getItem('token');
      const res = await fetch(`https://localhost:7176/user/DeleteUser?email=${encodeURIComponent(usuarioAEliminar.email)}`, {
        method: 'DELETE', headers: { accept: '*/*', Authorization: `Bearer ${token}` }
      });
      if (res.ok) { 
        mostrarToast('Usuario eliminado exitosamente', 'success'); 
        modalConfirmarVisible = false; 
        usuarioAEliminar = null; 
        await obtenerUsuarios(); 
      }
      else mostrarToast('Error al eliminar', 'error');
    } catch { mostrarToast('Error de conexión', 'error'); }
    finally { loading = false; }
  }

  onMount(() => {
    obtenerRolDesdeToken();
    obtenerUsuarios();
  });
</script>

{#if toast.visible}
  <div class="toast toast-{toast.tipo}">{toast.mensaje}</div>
{/if}

<div class="page">

  <h2 class="page-title">Gestión de Usuarios</h2>

  <div class="card">
    <div class="card-head">
      <span class="card-head-label">// nuevo usuario</span>
      <h3 class="card-head-title">Registrar usuario</h3>
    </div>
    <div class="card-body">
      <form on:submit|preventDefault={crearUsuario}>
        <div class="grid">

          <div class="field">
            <label>Nombre</label>
            <input bind:value={nuevoUsuario.firstName} type="text" maxlength="30"
              class:err={erroresCampos.firstName} placeholder="JUAN"
              on:keypress={soloLetras}
              on:input={e => { nuevoUsuario.firstName = limpiarEspacios(e).toUpperCase(); erroresCampos.firstName = null; }} />
            {#if erroresCampos.firstName}<p class="field-err">{erroresCampos.firstName}</p>{/if}
          </div>

          <div class="field">
            <label>Apellido</label>
            <input bind:value={nuevoUsuario.lastName} type="text" maxlength="30"
              class:err={erroresCampos.lastName} placeholder="PÉREZ"
              on:keypress={soloLetras}
              on:input={e => { nuevoUsuario.lastName = limpiarEspacios(e).toUpperCase(); erroresCampos.lastName = null; }} />
            {#if erroresCampos.lastName}<p class="field-err">{erroresCampos.lastName}</p>{/if}
          </div>

          <div class="field">
            <label>Cédula</label>
            <input bind:value={nuevoUsuario.cedula} type="text" maxlength="10"
              class:err={erroresCampos.cedula} placeholder="0912345678"
              on:keypress={soloNumeros}
              on:input={() => erroresCampos.cedula = null} />
            {#if erroresCampos.cedula}<p class="field-err">{erroresCampos.cedula}</p>{/if}
          </div>

          <div class="field">
            <label>Correo electrónico</label>
            <input bind:value={nuevoUsuario.email} type="text" maxlength="30"
              class:err={erroresCampos.email} placeholder="usuario@empresa.com"
              on:keydown={bloquearEspacio}
              on:input={e => { nuevoUsuario.email = limpiarEspacios(e); erroresCampos.email = null; }}
              on:blur={() => { if (!validarFormatoEmail(nuevoUsuario.email)) erroresCampos = { ...erroresCampos, email: 'El formato del correo electrónico no es válido.' }; }} />
            {#if erroresCampos.email}<p class="field-err">{erroresCampos.email}</p>{/if}
          </div>

          <div class="field">
            <label>Contraseña</label>
            <div class="input-group">
              <input bind:value={nuevoUsuario.password} type={mostrarPassword ? 'text' : 'password'} maxlength="30"
                class:err={erroresCampos.password} placeholder="••••••••"
                on:keydown={bloquearEspacio}
                on:input={e => { nuevoUsuario.password = limpiarEspacios(e); erroresCampos.password = null; }} />
              <button type="button" class="eye-btn" on:click={() => mostrarPassword = !mostrarPassword}>
                {mostrarPassword ? '🙈' : '👁️'}
              </button>
            </div>
            {#if erroresCampos.password}<p class="field-err">{erroresCampos.password}</p>{/if}
          </div>

          <div class="field">
            <label>Rol</label>
            <select bind:value={nuevoUsuario.role} class:err={erroresCampos.role} disabled={esAdministrator}
              on:change={() => erroresCampos.role = null}>
              <option value="" disabled>Seleccionar rol</option>
              {#if esSuperUser}<option value="Administrator">Administrador</option>{/if}
              <option value="Employee">Empleado</option>
            </select>
            {#if esAdministrator}<p class="hint">Solo puedes crear Empleados.</p>{/if}
            {#if erroresCampos.role}<p class="field-err">{erroresCampos.role}</p>{/if}
          </div>

        </div>

        <div class="form-footer">
          <button type="submit" class="btn-primary" disabled={loading}>
            {loading ? 'Procesando...' : '+ Crear usuario'}
          </button>
        </div>
      </form>
    </div>
  </div>

  <div class="card">
    <div class="card-head row-between">
      <div>
        <span class="card-head-label">// lista</span>
        <h3 class="card-head-title">Usuarios registrados <span class="count">{paginacion.totalCount}</span></h3>
      </div>
      <div class="page-size-wrap">
        <label>Mostrar</label>
        <select bind:value={paginacion.pageSize} on:change={() => cambiarPagina(1)}>
          <option value={5}>5</option>
          <option value={10}>10</option>
          <option value={20}>20</option>
          <option value={50}>50</option>
        </select>
      </div>
    </div>
    <div class="card-body no-pad">
      <table>
        <thead>
          <tr>
            <th>#</th>
            <th>Cédula</th>
            <th>Nombre</th>
            <th>Correo</th>
            <th>Rol</th>
            <th>Acciones</th>
          </tr>
        </thead>
        <tbody>
          {#if usuariosFiltrados.length === 0}
            <tr><td colspan="6" class="empty">No hay usuarios disponibles.</td></tr>
          {:else}
            {#each usuariosFiltrados as user, i}
              <tr>
                <td class="num">{(paginacion.pageNumber - 1) * paginacion.pageSize + i + 1}</td>
                <td class="mono">{user.cedula}</td>
                <td>{user.firstName} {user.lastName}</td>
                <td class="email">{user.email}</td>
                <td><span class="badge {badgeClass(user.role)}">{user.role}</span></td>
                <td>
                  <div class="actions">
                    <button class="btn-edit" on:click={() => abrirEditar(user)} disabled={loading}>Editar</button>
                    <button class="btn-del"  on:click={() => confirmarEliminacion(user)} disabled={loading}>Eliminar</button>
                  </div>
                </td>
              </tr>
            {/each}
          {/if}
        </tbody>
      </table>
    </div>

    {#if totalPaginas > 0}
      <div class="pagination">
        <span class="pag-info">Página {paginacion.pageNumber} de {totalPaginas}</span>
        <div class="pag-btns">
          <button on:click={() => cambiarPagina(1)} disabled={paginacion.pageNumber === 1}>«</button>
          <button on:click={() => cambiarPagina(paginacion.pageNumber - 1)} disabled={!paginacion.hasPreviousPage}>‹</button>
          {#each paginasVisibles as p}
            <button class:active={p === paginacion.pageNumber} on:click={() => cambiarPagina(p)}>{p}</button>
          {/each}
          <button on:click={() => cambiarPagina(paginacion.pageNumber + 1)} disabled={!paginacion.hasNextPage}>›</button>
          <button on:click={() => cambiarPagina(totalPaginas)} disabled={paginacion.pageNumber === totalPaginas}>»</button>
        </div>
      </div>
    {/if}
  </div>
</div>

{#if modalEditarVisible}
  <div class="overlay" on:click|self={cerrarModal}>
    <div class="modal">
      <div class="modal-head">
        <h3>Editar usuario</h3>
        <button on:click={cerrarModal}>✕</button>
      </div>
      <div class="modal-body">
        {#if loadingData}
          <div class="loading-center">Cargando datos...</div>
        {:else}
          <form on:submit|preventDefault={actualizarUsuario}>
            <div class="grid">

              <div class="field">
                <label>Nombre</label>
                <input bind:value={usuarioEdit.firstName} maxlength="30" class:err={erroresCamposEdit.firstName}
                  on:keypress={soloLetras}
                  on:input={e => { usuarioEdit.firstName = limpiarEspacios(e).toUpperCase(); erroresCamposEdit.firstName = null; }} />
                {#if erroresCamposEdit.firstName}<p class="field-err">{erroresCamposEdit.firstName}</p>{/if}
              </div>

              <div class="field">
                <label>Apellido</label>
                <input bind:value={usuarioEdit.lastName} maxlength="30" class:err={erroresCamposEdit.lastName}
                  on:keypress={soloLetras}
                  on:input={e => { usuarioEdit.lastName = limpiarEspacios(e).toUpperCase(); erroresCamposEdit.lastName = null; }} />
                {#if erroresCamposEdit.lastName}<p class="field-err">{erroresCamposEdit.lastName}</p>{/if}
              </div>

              <div class="field">
                <label>Cédula</label>
                <input bind:value={usuarioEdit.cedula} maxlength="10" class:err={erroresCamposEdit.cedula}
                  on:keypress={soloNumeros} on:input={() => erroresCamposEdit.cedula = null} />
                {#if erroresCamposEdit.cedula}<p class="field-err">{erroresCamposEdit.cedula}</p>{/if}
              </div>

              <div class="field">
                <label>Correo electrónico</label>
                <input bind:value={usuarioEdit.email} type="text" maxlength="30" class:err={erroresCamposEdit.email}
                  on:keydown={bloquearEspacio}
                  on:input={e => { usuarioEdit.email = limpiarEspacios(e); erroresCamposEdit.email = null; }}
                  on:blur={() => { if (!validarFormatoEmail(usuarioEdit.email)) erroresCamposEdit = { ...erroresCamposEdit, email: 'El formato del correo electrónico no es válido.' }; }} />
                {#if erroresCamposEdit.email}<p class="field-err">{erroresCamposEdit.email}</p>{/if}
              </div>

              <div class="field">
                <label>Nueva contraseña (opcional)</label>
                <div class="input-group">
                  <input bind:value={usuarioEdit.password} type={mostrarPasswordEdit ? 'text' : 'password'} maxlength="30"
                    class:err={erroresCamposEdit.password} placeholder="Dejar vacío para no cambiar"
                    on:keydown={bloquearEspacio}
                    on:input={e => { usuarioEdit.password = limpiarEspacios(e); erroresCamposEdit.password = null; }} />
                  <button type="button" class="eye-btn" on:click={() => mostrarPasswordEdit = !mostrarPasswordEdit}>
                    {mostrarPasswordEdit ? '🙈' : '👁️'}
                  </button>
                </div>
                {#if erroresCamposEdit.password}<p class="field-err">{erroresCamposEdit.password}</p>{/if}
              </div>

              <div class="field">
                <label>Rol</label>
                <select bind:value={usuarioEdit.role} disabled={esAdministrator}>
                  {#if esSuperUser}<option value="Administrator">Administrador</option>{/if}
                  <option value="Employee">Empleado</option>
                </select>
                {#if esAdministrator}<p class="hint">No puedes cambiar el rol.</p>{/if}
              </div>

            </div>
            <div class="modal-footer">
              <button type="submit" class="btn-primary" disabled={loading || loadingData}>Guardar cambios</button>
              <button type="button" class="btn-sec" on:click={cerrarModal}>Cancelar</button>
            </div>
          </form>
        {/if}
      </div>
    </div>
  </div>
{/if}

{#if modalConfirmarVisible}
  <div class="overlay" on:click|self={() => { modalConfirmarVisible = false; usuarioAEliminar = null; }}>
    <div class="modal modal-sm">
      <div class="modal-head danger">
        <h3>Confirmar eliminación</h3>
        <button on:click={() => { modalConfirmarVisible = false; usuarioAEliminar = null; }}>✕</button>
      </div>
      <div class="modal-body center">
        <p class="confirm-text">¿Eliminar al usuario?</p>
        {#if usuarioAEliminar}<p class="confirm-email">{usuarioAEliminar.email}</p>{/if}
        <p class="confirm-warn">Esta acción no se puede deshacer.</p>
      </div>
      <div class="modal-footer">
        <button class="btn-danger" on:click={eliminarUsuario} disabled={loading}>Sí, eliminar</button>
        <button class="btn-sec"   on:click={() => { modalConfirmarVisible = false; usuarioAEliminar = null; }}>Cancelar</button>
      </div>
    </div>
  </div>
{/if}

<style>
  /* ── Base ── */
  .page { display: flex; flex-direction: column; gap: 24px; font-family: 'Syne', sans-serif; }
  .page-title { font-size: 22px; font-weight: 700; color: #0d0d0d; display: flex; align-items: center; gap: 10px; }
  .page-title::before { content: '//'; font-family: 'Space Mono', monospace; color: #e8ff47; background: #0d0d0d; padding: 2px 6px; font-size: 14px; }

  /* ── Card ── */
  .card { background: #fff; border: 1px solid #e8e3da; }
  .card-head { padding: 18px 22px; border-bottom: 1px solid #e8e3da; background: #0d0d0d; }
  .card-head.row-between { display: flex; align-items: center; justify-content: space-between; }
  .card-head-label { font-family: 'Space Mono', monospace; font-size: 10px; color: #e8ff47; letter-spacing: 1px; display: block; margin-bottom: 2px; }
  .card-head-title { font-size: 14px; font-weight: 700; color: #fff; display: flex; align-items: center; gap: 10px; }
  .count { background: #e8ff47; color: #0d0d0d; font-family: 'Space Mono', monospace; font-size: 11px; font-weight: 700; padding: 2px 8px; }
  .card-body { padding: 22px; }
  .card-body.no-pad { padding: 0; }

  /* ── Grid formulario ── */
  .grid { display: grid; grid-template-columns: 1fr 1fr; gap: 16px; }

  /* ── Campos ── */
  .field { display: flex; flex-direction: column; gap: 5px; }
  .field label { font-size: 11px; font-weight: 600; letter-spacing: 1px; text-transform: uppercase; color: #666; }
  .field input, .field select {
    height: 44px; border: 1.5px solid #ddd; background: #fafafa;
    font-family: 'Syne', sans-serif; font-size: 14px; color: #0d0d0d;
    padding: 0 12px; outline: none; transition: border-color 0.15s;
  }
  .field input:focus, .field select:focus { border-color: #0d0d0d; background: #fff; }
  .field input.err, .field select.err { border-color: #e53e3e; }
  .field-err { font-size: 12px; color: #e53e3e; font-family: 'Space Mono', monospace; }
  .hint { font-size: 11px; color: #999; font-style: italic; }
  .disabled-input { background: #f0f0f0 !important; color: #999 !important; cursor: not-allowed; }

  /* ── Input group ── */
  .input-group { display: flex; }
  .input-group input { flex: 1; border-right: none; }
  .eye-btn { width: 44px; height: 44px; border: 1.5px solid #ddd; border-left: none; background: #f0f0f0; cursor: pointer; font-size: 14px; }

  /* ── Form footer ── */
  .form-footer { margin-top: 20px; display: flex; justify-content: flex-end; }

  /* ── Botones ── */
  .btn-primary { background: #0d0d0d; color: #e8ff47; border: none; font-family: 'Space Mono', monospace; font-size: 12px; font-weight: 700; letter-spacing: 1px; padding: 12px 24px; cursor: pointer; text-transform: uppercase; transition: background 0.15s; }
  .btn-primary:hover:not(:disabled) { background: #222; }
  .btn-primary:disabled { opacity: 0.5; cursor: not-allowed; }
  .btn-sec { background: #f0ede6; color: #0d0d0d; border: 1px solid #ddd; font-family: 'Space Mono', monospace; font-size: 12px; padding: 12px 20px; cursor: pointer; }
  .btn-danger { background: #c0392b; color: #fff; border: none; font-family: 'Space Mono', monospace; font-size: 12px; font-weight: 700; padding: 12px 20px; cursor: pointer; }
  .btn-danger:disabled { opacity: 0.5; }

  /* ── Tabla ── */
  table { width: 100%; border-collapse: collapse; }
  thead tr { background: #0d0d0d; }
  thead th { padding: 12px 16px; text-align: left; font-family: 'Space Mono', monospace; font-size: 10px; font-weight: 700; color: #e8ff47; letter-spacing: 1px; text-transform: uppercase; }
  tbody tr { border-bottom: 1px solid #f0ede6; transition: background 0.1s; }
  tbody tr:hover { background: #faf9f6; }
  tbody td { padding: 12px 16px; font-size: 13px; color: #333; }
  .num   { font-family: 'Space Mono', monospace; font-weight: 700; color: #0d0d0d; font-size: 12px; }
  .mono  { font-family: 'Space Mono', monospace; font-size: 12px; }
  .email { color: #555; font-size: 12px; }
  .empty { text-align: center; padding: 40px !important; color: #999; font-style: italic; }

  /* ── Badges ── */
  .badge { font-family: 'Space Mono', monospace; font-size: 10px; font-weight: 700; letter-spacing: 0.5px; padding: 3px 8px; text-transform: uppercase; }
  .badge-super { background: #0d0d0d; color: #e8ff47; }
  .badge-admin { background: #e8ff47; color: #0d0d0d; }
  .badge-emp   { background: #f0ede6; color: #555; border: 1px solid #ddd; }

  /* ── Acciones ── */
  .actions { display: flex; gap: 6px; }
  .btn-edit { background: #ff9500; color: #fff; border: none; padding: 6px 12px; font-size: 11px; font-weight: 700; cursor: pointer; font-family: 'Space Mono', monospace; transition: background 0.15s; }
  .btn-edit:hover:not(:disabled) { background: #e07e00; }
  .btn-del  { background: #c0392b; color: #fff; border: none; padding: 6px 12px; font-size: 11px; font-weight: 700; cursor: pointer; font-family: 'Space Mono', monospace; transition: background 0.15s; }
  .btn-del:hover:not(:disabled) { background: #a93226; }
  .btn-edit:disabled, .btn-del:disabled { opacity: 0.4; cursor: not-allowed; }

  /* ── Paginación ── */
  .pagination { display: flex; align-items: center; justify-content: space-between; padding: 14px 22px; border-top: 1px solid #f0ede6; }
  .pag-info { font-size: 12px; color: #999; font-family: 'Space Mono', monospace; }
  .pag-btns { display: flex; gap: 4px; }
  .pag-btns button { width: 32px; height: 32px; border: 1.5px solid #ddd; background: #fff; font-family: 'Space Mono', monospace; font-size: 12px; cursor: pointer; transition: all 0.1s; }
  .pag-btns button:hover:not(:disabled) { border-color: #0d0d0d; }
  .pag-btns button.active { background: #0d0d0d; color: #e8ff47; border-color: #0d0d0d; }
  .pag-btns button:disabled { opacity: 0.3; cursor: not-allowed; }

  /* ── Page size ── */
  .page-size-wrap { display: flex; align-items: center; gap: 8px; }
  .page-size-wrap label { font-size: 11px; color: #ccc; font-family: 'Space Mono', monospace; }
  .page-size-wrap select { background: rgba(255,255,255,0.1); color: #fff; border: 1px solid rgba(255,255,255,0.2); padding: 4px 8px; font-family: 'Space Mono', monospace; font-size: 12px; }

  /* ── Modal overlay ── */
  .overlay { position: fixed; inset: 0; background: rgba(0,0,0,0.6); display: flex; align-items: center; justify-content: center; z-index: 1000; }
  .modal { background: #fff; width: 100%; max-width: 640px; max-height: 90vh; overflow-y: auto; }
  .modal-sm { max-width: 400px; }
  .modal-head { display: flex; align-items: center; justify-content: space-between; padding: 18px 22px; background: #0d0d0d; }
  .modal-head h3 { font-size: 14px; font-weight: 700; color: #fff; }
  .modal-head.danger { background: #c0392b; }
  .modal-head button { background: none; border: none; color: #fff; font-size: 16px; cursor: pointer; }
  .modal-body { padding: 22px; }
  .modal-body.center { text-align: center; }
  .modal-footer { display: flex; gap: 10px; padding: 16px 22px; border-top: 1px solid #f0ede6; justify-content: flex-end; }
  .loading-center { text-align: center; padding: 40px; font-family: 'Space Mono', monospace; color: #999; }

  /* ── Confirmación ── */
  .confirm-text  { font-size: 16px; font-weight: 700; margin-bottom: 8px; }
  .confirm-email { font-family: 'Space Mono', monospace; font-size: 13px; color: #555; margin-bottom: 12px; }
  .confirm-warn  { font-size: 12px; color: #c0392b; }

  /* ── Toast ── */
  .toast { position: fixed; top: 20px; right: 20px; z-index: 2000; padding: 14px 20px; font-family: 'Space Mono', monospace; font-size: 12px; font-weight: 700; min-width: 260px; border-left: 4px solid; }
  .toast-success { background: #f0fff4; color: #276749; border-color: #38a169; }
  .toast-error   { background: #fff5f5; color: #c0392b;  border-color: #c0392b; }
  .toast-warning { background: #fffbeb; color: #b7791f;  border-color: #e9a92a; }
</style>