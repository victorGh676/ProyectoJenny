<script>
  import { goto } from '$app/navigation';
  import { page } from '$app/stores';
  import { onMount } from 'svelte';

  let fullName = $state('');
  let userEmail = $state('');

  // ─── RUTAS Y MENÚ DEL EMPLEADO ─────────────────────────────
  const navItems = [
    { label: 'Productos',   icon: 'productos', route: '/sales/productos', badge: 'STOCK' },
    { label: 'Clientes',    icon: 'clientes',  route: '/sales/clientes',  badge: 'CRM'   },
    { label: 'Facturas',    icon: 'facturas',  route: '/sales/facturas',  badge: 'DOCS'  },
    { label: 'Nueva Venta', icon: 'venta',     route: '/sales/order',     badge: 'VENTA' },
  ];

  const titleMap = {
    '/sales/productos': 'Productos',
    '/sales/clientes':  'Gestión de clientes',
    '/sales/facturas':  'Facturas',
    '/sales/order':     'Nueva venta',
  };

  let currentTitle = $derived(titleMap[$page.url.pathname] || 'Portal de ventas');
  let currentPath  = $derived($page.url.pathname);

  onMount(() => {
    const token = localStorage.getItem('token');
    
    // Si no hay token, lo mandamos al login
    if (!token) {
      goto('/login');
      return;
    }
    
    fullName  = localStorage.getItem('fullName') || 'Usuario';
    userEmail = localStorage.getItem('email') || '';
  });

  function logout() {
    localStorage.clear();
    goto('/login');
  }

  function initials(name) {
    return name.split(' ').map(w => w[0]).slice(0, 2).join('').toUpperCase() || 'US';
  }
</script>

<svelte:head>
  <link rel="preconnect" href="https://fonts.googleapis.com" />
  <link href="https://fonts.googleapis.com/css2?family=Space+Mono:wght@400;700&family=Syne:wght@400;600;700&display=swap" rel="stylesheet" />
</svelte:head>

<div class="shell">

  <aside class="sidebar">
    <div class="sidebar-top">
      <div class="brand">
        <div class="brand-logo">NW</div>
        <div>
          <div class="brand-name">NorthWind</div>
          <div class="brand-sub">Sales · Portal</div>
        </div>
      </div>

      <nav class="nav">
        {#each navItems as item}
          <a
            href={item.route}
            class="nav-item"
            class:active={currentPath === item.route}
          >
            <span class="nav-icon">
              {#if item.icon === 'productos'}
                <svg width="15" height="15" viewBox="0 0 20 20" fill="currentColor"><path d="M4 3a2 2 0 100 4h12a2 2 0 100-4H4zM3 8h14v7a2 2 0 01-2 2H5a2 2 0 01-2-2V8z"/></svg>
              {:else if item.icon === 'clientes'}
                <svg width="15" height="15" viewBox="0 0 20 20" fill="currentColor"><path fill-rule="evenodd" d="M10 9a3 3 0 100-6 3 3 0 000 6zm-7 9a7 7 0 1114 0H3z" clip-rule="evenodd"/></svg>
              {:else if item.icon === 'facturas'}
                <svg width="15" height="15" viewBox="0 0 20 20" fill="currentColor"><path fill-rule="evenodd" d="M4 4a2 2 0 012-2h4.586A2 2 0 0112 2.586L15.414 6A2 2 0 0116 7.414V16a2 2 0 01-2 2H6a2 2 0 01-2-2V4zm2 6a1 1 0 011-1h6a1 1 0 110 2H7a1 1 0 01-1-1zm1 3a1 1 0 100 2h6a1 1 0 100-2H7z" clip-rule="evenodd"/></svg>
              {:else if item.icon === 'venta'}
                <svg width="15" height="15" viewBox="0 0 20 20" fill="currentColor"><path d="M3 1a1 1 0 000 2h1.22l.305 1.222a.997.997 0 00.01.042l1.358 5.43-.893.892C3.74 11.846 4.632 14 6.414 14H15a1 1 0 000-2H6.414l1-1H14a1 1 0 00.894-.553l3-6A1 1 0 0017 3H6.28l-.31-1.243A1 1 0 005 1H3zM16 16.5a1.5 1.5 0 11-3 0 1.5 1.5 0 013 0zM6.5 18a1.5 1.5 0 100-3 1.5 1.5 0 000 3z"/></svg>
              {/if}
            </span>
            <span class="nav-label">{item.label}</span>
            <span class="nav-badge">{item.badge}</span>
          </a>
        {/each}
      </nav>
    </div>

    <div class="sidebar-bottom">
      <a href="/sales/perfil" class="nav-item" class:active={currentPath === '/sales/perfil'}>
        <span class="nav-icon">
          <svg width="15" height="15" viewBox="0 0 20 20" fill="currentColor"><path fill-rule="evenodd" d="M18 10a8 8 0 11-16 0 8 8 0 0116 0zm-6-3a2 2 0 11-4 0 2 2 0 014 0zm-2 4a5 5 0 00-4.546 2.916A5.986 5.986 0 0010 16a5.986 5.986 0 004.546-2.084A5 5 0 0010 11z" clip-rule="evenodd"/></svg>
        </span>
        <span class="nav-label">Perfil</span>
      </a>
      <button class="nav-item nav-logout" onclick={logout}>
        <span class="nav-icon">
          <svg width="15" height="15" viewBox="0 0 20 20" fill="currentColor"><path fill-rule="evenodd" d="M3 3a1 1 0 00-1 1v12a1 1 0 001 1h7a1 1 0 100-2H4V5h6a1 1 0 100-2H3zm11.293 4.293a1 1 0 011.414 0l2 2a1 1 0 010 1.414l-2 2a1 1 0 01-1.414-1.414L16.586 11H9a1 1 0 110-2h7.586l-1.293-1.293a1 1 0 010-1.414z" clip-rule="evenodd"/></svg>
        </span>
        <span class="nav-label">Cerrar sesión</span>
      </button>
    </div>
  </aside>

  <div class="main">
    <header class="topbar">
      <div class="topbar-left">
        <span class="topbar-slash">/</span>
        <span class="topbar-title">{currentTitle}</span>
      </div>
      <div class="topbar-right">
        <div class="user-chip">
          <div class="user-avatar">{initials(fullName)}</div>
          <span class="user-name">{fullName}</span>
        </div>
      </div>
    </header>

    <main class="content">
      <slot />
    </main>
  </div>

</div>

<style>
  *, *::before, *::after { box-sizing: border-box; margin: 0; padding: 0; }

  .shell {
    display: flex;
    width: 100vw;
    height: 100vh;
    overflow: hidden;
    font-family: 'Syne', sans-serif;
    background: #f0ede6;
  }

  /* ── Sidebar ── */
  .sidebar {
    width: 230px;
    min-width: 230px;
    height: 100vh;
    background: #0d0d0d;
    display: flex;
    flex-direction: column;
    justify-content: space-between;
    padding: 0;
    border-right: 1px solid #1a1a1a;
  }

  .sidebar-top { display: flex; flex-direction: column; }
  .sidebar-bottom { padding: 12px 10px 16px; border-top: 1px solid #1a1a1a; }

  .brand {
    display: flex; align-items: center; gap: 12px;
    padding: 22px 18px;
    border-bottom: 1px solid #1a1a1a;
  }
  .brand-logo {
    width: 36px; height: 36px;
    background: #e8ff47;
    color: #0d0d0d;
    font-family: 'Space Mono', monospace;
    font-size: 13px; font-weight: 700;
    display: flex; align-items: center; justify-content: center;
  }
  .brand-name { color: #fff; font-size: 14px; font-weight: 700; line-height: 1.2; }
  .brand-sub  { color: #444; font-size: 10px; font-family: 'Space Mono', monospace; letter-spacing: 1px; }

  .nav { padding: 10px; display: flex; flex-direction: column; gap: 2px; }

  .nav-item {
    display: flex; align-items: center; gap: 10px;
    padding: 9px 10px;
    color: #555;
    font-size: 13px; font-weight: 600;
    text-decoration: none;
    background: none; border: none; cursor: pointer;
    width: 100%; text-align: left;
    transition: color 0.15s, background 0.15s;
    position: relative;
  }
  .nav-item:hover { color: #fff; background: #1a1a1a; }
  .nav-item.active {
    color: #e8ff47;
    background: #161616;
  }
  .nav-item.active::before {
    content: '';
    position: absolute;
    left: 0; top: 4px; bottom: 4px;
    width: 2px;
    background: #e8ff47;
  }

  .nav-icon { display: flex; align-items: center; flex-shrink: 0; }
  .nav-label { flex: 1; }

  .nav-badge {
    font-family: 'Space Mono', monospace;
    font-size: 9px;
    color: #333;
    letter-spacing: 0.5px;
  }
  .nav-item.active .nav-badge { color: #6a7a00; }

  .nav-logout { color: #5a2d2d; }
  .nav-logout:hover { color: #ff6b6b; background: #1a0d0d; }

  /* ── Main area ── */
  .main { flex: 1; display: flex; flex-direction: column; overflow: hidden; min-width: 0; }

  .topbar {
    height: 54px;
    background: #fff;
    border-bottom: 1px solid #e8e3da;
    display: flex; align-items: center; justify-content: space-between;
    padding: 0 24px;
  }
  .topbar-left { display: flex; align-items: center; gap: 8px; }
  .topbar-slash {
    font-family: 'Space Mono', monospace;
    font-size: 18px;
    color: #e8ff47;
    background: #0d0d0d;
    width: 28px; height: 28px;
    display: flex; align-items: center; justify-content: center;
  }
  .topbar-title { font-size: 14px; font-weight: 700; color: #0d0d0d; }

  .topbar-right { display: flex; align-items: center; gap: 12px; }

  .user-chip {
    display: flex; align-items: center; gap: 8px;
    background: #f0ede6;
    padding: 4px 12px 4px 4px;
    border: 1px solid #e0d9ce;
  }
  .user-avatar {
    width: 28px; height: 28px;
    background: #0d0d0d;
    color: #e8ff47;
    font-family: 'Space Mono', monospace;
    font-size: 11px; font-weight: 700;
    display: flex; align-items: center; justify-content: center;
  }
  .user-name { font-size: 12px; font-weight: 600; color: #333; }

  .content { flex: 1; overflow-y: auto; padding: 28px; background: #f0ede6; }
</style>