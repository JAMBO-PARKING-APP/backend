(() => {
    const themeToggle = document.querySelector('[data-theme-toggle]');
    if (!themeToggle) return;

    themeToggle.addEventListener('click', () => {
        const nextTheme = document.documentElement.dataset.theme === 'dark' ? 'light' : 'dark';
        document.documentElement.dataset.theme = nextTheme;
        window.localStorage.setItem('theme', nextTheme);
    });
})();
