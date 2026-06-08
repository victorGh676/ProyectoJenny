import { writable } from 'svelte/store';

function createAuthStore() {
  const { subscribe, set, update } = writable({
    token: typeof localStorage !== 'undefined' ? localStorage.getItem('token') : null,
    role: typeof localStorage !== 'undefined' ? localStorage.getItem('role') : null,
    email: typeof localStorage !== 'undefined' ? localStorage.getItem('email') : null,
    fullName: typeof localStorage !== 'undefined' ? localStorage.getItem('fullName') : null,
  });

  return {
    subscribe,
    login(data) {
      localStorage.setItem('token', data.token);
      localStorage.setItem('role', data.role);
      localStorage.setItem('email', data.email);
      localStorage.setItem('fullName', data.fullName || '');
      set(data);
    },
    logout() {
      localStorage.clear();
      set({ token: null, role: null, email: null, fullName: null });
    },
    clear() {
      localStorage.clear();
      set({ token: null, role: null, email: null, fullName: null });
    }
  };
}

export const auth = createAuthStore();