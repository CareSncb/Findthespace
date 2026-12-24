import { defineConfig } from "@playwright/test";
export default defineConfig({
  testMatch: "**/app.spec.ts",
  timeout: 60000,
  workers: 1,
  use: {
    browserName: "webkit",
    baseURL: "http://127.0.0.1:4189",
    hasTouch: true,
  },
  globalSetup: "./serve.ts",
});
