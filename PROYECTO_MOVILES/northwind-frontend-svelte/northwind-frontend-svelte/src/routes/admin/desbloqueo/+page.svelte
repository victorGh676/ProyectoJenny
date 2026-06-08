<!-- ARCHIVO: src/routes/admin/desbloqueo/+page.svelte -->
<script>
  import { onMount } from 'svelte';

  // ── Estado ────────────────────────────────────────────────────
  let usuarios  = $state([]);
  let loading   = $state(false);

  let paginacion = $state({
    pageNumber: 1, pageSize: 10, totalCount: 0,
    totalPages: 0, hasPreviousPage: false, hasNextPage: false
  });

  let usuarioADesbloquear = $state(null);

  // ── Modal unificado ───────────────────────────────────────────
  let modal = $state({ visible: false, tipo: '', mensaje: '', subMensaje: '' });

  function mostrarNotificacion(tipo, mensaje, subMensaje = '') {
    modal = { visible: true, tipo, mensaje, subMensaje };
  }
  function cerrarModal() {
    modal = { ...modal, visible: false };
    usuarioADesbloquear = null;
  }

  // ── Utils ─────────────────────────────────────────────────────
  function formatearFecha(fecha) {
    if (!fecha) return 'Indefinido';
    return new Date(fecha).toLocaleString();
  }

  // ── API ───────────────────────────────────────────────────────
  async function obtenerUsuariosBloqueados() {
    loading = true;
    try {
      const token = localStorage.getItem('token');
      const params = new URLSearchParams({
        pageNumber: paginacion.pageNumber,
        pageSize:   paginacion.pageSize
      });
      const res = await fetch(`https://localhost:7176/user/GetLockedOutUsers?${params}`, {
        headers: { accept: '*/*', Authorization: `Bearer ${token}` }
      });
      if (!res.ok) throw new Error();
      const data = await res.json();
      
      // Filtramos la lista para excluir al admin
      usuarios = data.items.filter(u => u.email !== 'admin@gmail.com');
      
      // Opcional: restarle 1 al totalCount si el admin estaba en esta página
      let adminOculto = data.items.length - usuarios.length;
      paginacion.totalCount      = data.totalCount - adminOculto;
      
      paginacion.totalPages      = data.totalPages;
      paginacion.totalPages      = data.totalPages;
      paginacion.hasPreviousPage = data.hasPreviousPage;
      paginacion.hasNextPage     = data.hasNextPage;
    } catch {
      mostrarNotificacion('error', 'No se pudieron cargar los usuarios bloqueados.');
    } finally {
      loading = false;
    }
  }

  function cambiarPagina(delta) {
    const nueva = paginacion.pageNumber + delta;
    if (nueva > 0 && nueva <= paginacion.totalPages) {
      paginacion.pageNumber = nueva;
      obtenerUsuariosBloqueados();
    }
  }

  function confirmarDesbloqueo(user) {
    usuarioADesbloquear = user;
    mostrarNotificacion(
      'confirmacion',
      `¿Desbloquear la cuenta de ${user.firstName}?`,
      `Correo: ${user.email}`
    );
  }

  async function ejecutarDesbloqueo() {
    if (!usuarioADesbloquear) return;
    loading = true;
    modal = { ...modal, visible: false };
    try {
      const token = localStorage.getItem('token');
      const res = await fetch('https://localhost:7176/user/UnlockUser', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', accept: '*/*', Authorization: `Bearer ${token}` },
        body: JSON.stringify({ email: usuarioADesbloquear.email })
      });
      if (!res.ok) throw new Error();
      mostrarNotificacion('exito', 'Cuenta desbloqueada exitosamente.');
      obtenerUsuariosBloqueados();
    } catch {
      mostrarNotificacion('error', 'No se pudo desbloquear la cuenta.');
    } finally {
      loading = false;
      usuarioADesbloquear = null;
    }
  }

  onMount(() => obtenerUsuariosBloqueados());
</script>

<!-- ── Modal unificado ── -->
{#if modal.visible}
  <div class="overlay" onclick={(e) => { if (e.target === e.currentTarget) cerrarModal(); }}>
    <div class="modal modal-sm">

      <div class="modal-head {modal.tipo === 'error' || modal.tipo === 'confirmacion' ? 'danger' : 'success'}">
        <h3>
          {#if modal.tipo === 'exito'}✔ ¡Éxito!
          {:else if modal.tipo === 'confirmacion'}? Confirmar
          {:else}⚠ Error{/if}
        </h3>
        <button onclick={cerrarModal}>✕</button>
      </div>

      <div class="modal-body center">
        <p class="confirm-text">{modal.mensaje}</p>
        {#if modal.subMensaje}<p class="confirm-sub">{modal.subMensaje}</p>{/if}
      </div>

      <div class="modal-footer">
        {#if modal.tipo === 'confirmacion'}
          <button class="btn-unlock-modal" onclick={ejecutarDesbloqueo} disabled={loading}>
            Sí, desbloquear
          </button>
          <button class="btn-sec" onclick={cerrarModal}>Cancelar</button>
        {:else}
          <button class="btn-primary" onclick={cerrarModal}>Cerrar</button>
        {/if}
      </div>

    </div>
  </div>
{/if}

<!-- ── Página ── -->
<div class="page">

  <h2 class="page-title">Desbloqueo de Cuentas</h2>

  <div class="card">
    <div class="card-head row-between">
      <div>
        <span class="card-head-label">// seguridad</span>
        <h3 class="card-head-title">
          Usuarios bloqueados <span class="count">{paginacion.totalCount}</span>
        </h3>
      </div>
      <button class="btn-refresh" onclick={obtenerUsuariosBloqueados} disabled={loading}>
        {loading ? '...' : '↺ Refrescar'}
      </button>
    </div>

    <div class="card-body no-pad">
      <table>
        <thead>
          <tr>
            <th>Cédula</th>
            <th>Nombre</th>
            <th>Correo</th>
            <th>Fin del bloqueo</th>
            <th>Acción</th>
          </tr>
        </thead>
        <tbody>
          {#if loading}
            <tr><td colspan="5" class="empty">Cargando...</td></tr>
          {:else if usuarios.length === 0}
            <tr>
              <td colspan="5" class="empty">
                ✔ No hay usuarios bloqueados en este momento.
              </td>
            </tr>
          {:else}
            {#each usuarios as user}
              <tr>
                <td class="mono">{user.cedula}</td>
                <td class="bold">{user.firstName} {user.lastName}</td>
                <td class="email">{user.email}</td>
                <td>
                  <span class="badge badge-warn">
                    ⏱ {formatearFecha(user.lockoutEnd)}
                  </span>
                </td>
                <td>
                  <button
                    class="btn-unlock"
                    onclick={() => confirmarDesbloqueo(user)}
                    disabled={loading}
                  >
                    🔓 Desbloquear
                  </button>
                </td>
              </tr>
            {/each}
          {/if}
        </tbody>
      </table>
    </div>

    {#if paginacion.totalPages > 1}
      <div class="pagination">
        <span class="pag-info">
          Página <strong>{paginacion.pageNumber}</strong> de <strong>{paginacion.totalPages}</strong>
        </span>
        <div class="pag-btns">
          <button onclick={() => cambiarPagina(-1)} disabled={!paginacion.hasPreviousPage}>‹</button>
          <button class="active">{paginacion.pageNumber}</button>
          <button onclick={() => cambiarPagina(1)} disabled={!paginacion.hasNextPage}>›</button>
        </div>
      </div>
    {/if}
  </div>

</div>

<style>
  .page { display: flex; flex-direction: column; gap: 24px; font-family: 'Syne', sans-serif; }
  .page-title {
    font-size: 22px; font-weight: 700; color: #0d0d0d;
    display: flex; align-items: center; gap: 10px;
  }
  .page-title::before {
    content: '//'; font-family: 'Space Mono', monospace;
    color: #e8ff47; background: #0d0d0d; padding: 2px 6px; font-size: 14px;
  }

  /* ── Card ── */
  .card { background: #fff; border: 1px solid #e8e3da; }
  .card-head {
    padding: 18px 22px; border-bottom: 1px solid #e8e3da; background: #0d0d0d;
  }
  .card-head.row-between { display: flex; align-items: center; justify-content: space-between; }
  .card-head-label {
    font-family: 'Space Mono', monospace; font-size: 10px;
    color: #e8ff47; letter-spacing: 1px; display: block; margin-bottom: 2px;
  }
  .card-head-title {
    font-size: 14px; font-weight: 700; color: #fff;
    display: flex; align-items: center; gap: 10px;
  }
  .count {
    background: #e8ff47; color: #0d0d0d;
    font-family: 'Space Mono', monospace; font-size: 11px; font-weight: 700; padding: 2px 8px;
  }
  .card-body.no-pad { padding: 0; }

  /* ── Botón refrescar ── */
  .btn-refresh {
    background: rgba(255,255,255,0.1); color: #fff;
    border: 1px solid rgba(255,255,255,0.25); padding: 7px 14px;
    font-family: 'Space Mono', monospace; font-size: 11px; cursor: pointer;
    transition: background 0.15s;
  }
  .btn-refresh:hover:not(:disabled) { background: rgba(255,255,255,0.2); }
  .btn-refresh:disabled { opacity: 0.4; cursor: not-allowed; }

  /* ── Tabla ── */
  table { width: 100%; border-collapse: collapse; }
  thead tr { background: #0d0d0d; }
  thead th {
    padding: 12px 16px; text-align: left;
    font-family: 'Space Mono', monospace; font-size: 10px;
    font-weight: 700; color: #e8ff47; letter-spacing: 1px; text-transform: uppercase;
  }
  tbody tr { border-bottom: 1px solid #f0ede6; transition: background 0.1s; }
  tbody tr:hover { background: #faf9f6; }
  tbody td { padding: 12px 16px; font-size: 13px; color: #333; }
  .mono  { font-family: 'Space Mono', monospace; font-size: 12px; font-weight: 700; color: #0d0d0d; }
  .bold  { font-weight: 600; }
  .email { color: #555; font-size: 12px; }
  .empty { text-align: center; padding: 40px !important; color: #999; font-style: italic; }

  /* ── Badge ── */
  .badge { font-family: 'Space Mono', monospace; font-size: 10px; font-weight: 700; padding: 3px 8px; }
  .badge-warn { background: #fffbeb; color: #b7791f; border: 1px solid #f6d860; }

  /* ── Botón desbloquear ── */
  .btn-unlock {
    background: #27ae60; color: #fff; border: none;
    padding: 6px 14px; font-size: 11px; font-weight: 700;
    cursor: pointer; font-family: 'Space Mono', monospace;
    transition: background 0.15s, transform 0.1s;
  }
  .btn-unlock:hover:not(:disabled) { background: #219150; transform: translateY(-1px); }
  .btn-unlock:disabled { opacity: 0.4; cursor: not-allowed; }

  /* ── Paginación ── */
  .pagination {
    display: flex; align-items: center; justify-content: space-between;
    padding: 14px 22px; border-top: 1px solid #f0ede6;
  }
  .pag-info { font-size: 12px; color: #999; font-family: 'Space Mono', monospace; }
  .pag-btns { display: flex; gap: 4px; }
  .pag-btns button {
    width: 32px; height: 32px; border: 1.5px solid #ddd;
    background: #fff; font-family: 'Space Mono', monospace; font-size: 12px; cursor: pointer;
    transition: border-color 0.15s;
  }
  .pag-btns button:hover:not(:disabled) { border-color: #0d0d0d; }
  .pag-btns button.active { background: #0d0d0d; color: #e8ff47; border-color: #0d0d0d; }
  .pag-btns button:disabled { opacity: 0.3; cursor: not-allowed; }

  /* ── Modal ── */
  .overlay {
    position: fixed; inset: 0; background: rgba(0,0,0,0.6);
    display: flex; align-items: center; justify-content: center; z-index: 1000;
  }
  .modal { background: #fff; width: 100%; max-width: 420px; }
  .modal-sm { max-width: 420px; }
  .modal-head {
    display: flex; align-items: center; justify-content: space-between;
    padding: 18px 22px; background: #0d0d0d;
  }
  .modal-head h3 { font-size: 14px; font-weight: 700; color: #fff; }
  .modal-head.danger  { background: #c0392b; }
  .modal-head.success { background: #27ae60; }
  .modal-head button  { background: none; border: none; color: #fff; font-size: 16px; cursor: pointer; }
  .modal-body { padding: 22px; }
  .modal-body.center { text-align: center; }
  .modal-footer {
    display: flex; gap: 10px; padding: 16px 22px;
    border-top: 1px solid #f0ede6; justify-content: flex-end;
  }

  .confirm-text { font-size: 15px; font-weight: 700; margin-bottom: 6px; color: #0d0d0d; }
  .confirm-sub  { font-size: 12px; color: #777; font-family: 'Space Mono', monospace; }

  /* ── Botones modal ── */
  .btn-primary {
    background: #0d0d0d; color: #e8ff47; border: none;
    font-family: 'Space Mono', monospace; font-size: 12px; font-weight: 700;
    letter-spacing: 1px; padding: 12px 24px; cursor: pointer; text-transform: uppercase;
  }
  .btn-primary:hover { background: #222; }
  .btn-sec {
    background: #f0ede6; color: #0d0d0d; border: 1px solid #ddd;
    font-family: 'Space Mono', monospace; font-size: 12px; padding: 12px 20px; cursor: pointer;
  }
  .btn-unlock-modal {
    background: #27ae60; color: #fff; border: none;
    font-family: 'Space Mono', monospace; font-size: 12px; font-weight: 700;
    padding: 12px 20px; cursor: pointer;
  }
  .btn-unlock-modal:hover:not(:disabled) { background: #219150; }
  .btn-unlock-modal:disabled { opacity: 0.5; cursor: not-allowed; }
</style>