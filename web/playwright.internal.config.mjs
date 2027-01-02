import {defineConfig} from '@playwright/test';
export default defineConfig({
  testDir:'./tests',testMatch:'internal-browser.spec.mjs',timeout:180000,workers:1,
  use:{baseURL:'http://127.0.0.1:8812',browserName:'chromium',viewport:{width:320,height:720}},
  webServer:{command:'node tests/serve-static.mjs --internal',url:'http://127.0.0.1:8812/play/',reuseExistingServer:false}
});
