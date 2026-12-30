import { defineConfig } from '@playwright/test';
export default defineConfig({testDir:'./tests',testMatch:'browser.spec.mjs',timeout:180000,workers:1,use:{baseURL:'http://127.0.0.1:8812',browserName:'chromium',viewport:{width:320,height:720}},webServer:{command:'python3 -m http.server 8812 --bind 127.0.0.1 --directory dist',url:'http://127.0.0.1:8812/',reuseExistingServer:false}});
