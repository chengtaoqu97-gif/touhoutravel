package io.github.chengtaoqu97.touhoutravel;

import android.annotation.SuppressLint;
import android.app.Activity;
import android.content.ActivityNotFoundException;
import android.content.Intent;
import android.graphics.Color;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.view.View;
import android.view.WindowInsets;
import android.view.WindowInsetsController;
import android.webkit.ValueCallback;
import android.webkit.WebChromeClient;
import android.webkit.WebResourceRequest;
import android.webkit.WebResourceResponse;
import android.webkit.WebSettings;
import android.webkit.WebView;
import android.webkit.WebViewClient;
import android.widget.TextView;
import android.widget.Toast;

import java.io.ByteArrayInputStream;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.util.Collections;
import java.util.Locale;

public final class GameActivity extends Activity {
    private static final String HOST = "appassets.androidplatform.net";
    private static final String ENTRY = "https://" + HOST + "/index.html";
    private WebView web;

    @Override
    @SuppressLint("SetJavaScriptEnabled")
    protected void onCreate(Bundle state) {
        super.onCreate(state);
        try {
            web = new WebView(this);
        } catch (RuntimeException missingWebView) {
            showWebViewHelp();
            return;
        }
        web.setBackgroundColor(Color.rgb(18, 36, 33));
        WebSettings settings = web.getSettings();
        settings.setJavaScriptEnabled(true);
        settings.setDomStorageEnabled(true);
        settings.setAllowFileAccess(false);
        settings.setAllowContentAccess(false);
        settings.setMediaPlaybackRequiresUserGesture(true);
        settings.setSupportMultipleWindows(false);
        settings.setMixedContentMode(WebSettings.MIXED_CONTENT_NEVER_ALLOW);
        settings.setTextZoom(100);
        settings.setUserAgentString(settings.getUserAgentString() + " TouhouTravelAndroid/0.12.1");
        web.setWebChromeClient(new WebChromeClient());
        web.setWebViewClient(new LocalGameClient());
        setContentView(web);
        web.post(new Runnable() {
            @Override
            public void run() {
                hideSystemBars();
            }
        });
        web.loadUrl(ENTRY);
    }

    private void showWebViewHelp() {
        TextView message = new TextView(this);
        message.setGravity(android.view.Gravity.CENTER);
        message.setPadding(36, 24, 36, 24);
        message.setBackgroundColor(Color.rgb(18, 36, 33));
        message.setTextColor(Color.WHITE);
        message.setText("请在系统设置或应用商店启用并更新 Android System WebView，然后重新打开游戏。");
        setContentView(message);
    }

    private void hideSystemBars() {
        // A window may receive focus callbacks before the activity has attached content.
        View decor = getWindow().peekDecorView();
        if (decor == null || !decor.isAttachedToWindow()) return;
        if (Build.VERSION.SDK_INT >= 30) {
            WindowInsetsController controller = decor.getWindowInsetsController();
            if (controller != null) {
                controller.setSystemBarsBehavior(WindowInsetsController.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE);
                controller.hide(WindowInsets.Type.systemBars());
            }
        } else {
            decor.setSystemUiVisibility(View.SYSTEM_UI_FLAG_FULLSCREEN
                    | View.SYSTEM_UI_FLAG_HIDE_NAVIGATION | View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY);
        }
    }

    @Override
    public void onWindowFocusChanged(boolean focused) {
        super.onWindowFocusChanged(focused);
        if (focused) hideSystemBars();
    }

    @Override
    protected void onPause() {
        if (web != null) {
            web.evaluateJavascript("window.touhouNativePause?.(true)", null);
            web.onPause();
        }
        super.onPause();
    }

    @Override
    protected void onResume() {
        super.onResume();
        if (web != null) {
            web.onResume();
            web.evaluateJavascript("window.touhouNativePause?.(false)", null);
        }
    }

    @Override
    public void onBackPressed() {
        if (web == null) {
            super.onBackPressed();
            return;
        }
        web.evaluateJavascript("window.touhouNativeBack?.() === true", new ValueCallback<String>() {
            @Override
            public void onReceiveValue(String handled) {
                if (!"true".equals(handled)) finish();
            }
        });
    }

    @Override
    protected void onDestroy() {
        if (web != null) {
            web.stopLoading();
            if (web.getParent() instanceof android.view.ViewGroup) {
                ((android.view.ViewGroup) web.getParent()).removeView(web);
            }
            web.destroy();
            web = null;
        }
        super.onDestroy();
    }

    private static boolean isLocal(Uri uri) {
        return "https".equals(uri.getScheme()) && HOST.equals(uri.getHost()) && uri.getPort() == -1;
    }

    private final class LocalGameClient extends WebViewClient {
        @Override
        public boolean shouldOverrideUrlLoading(WebView view, WebResourceRequest request) {
            Uri uri = request.getUrl();
            if (isLocal(uri)) return false;
            if (request.isForMainFrame() && request.hasGesture() && "https".equals(uri.getScheme())) {
                try {
                    startActivity(new Intent(Intent.ACTION_VIEW, uri));
                } catch (ActivityNotFoundException unavailable) {
                    Toast.makeText(GameActivity.this, "没有可打开链接的浏览器", Toast.LENGTH_SHORT).show();
                }
            }
            return true;
        }

        @Override
        public WebResourceResponse shouldInterceptRequest(WebView view, WebResourceRequest request) {
            Uri uri = request.getUrl();
            if (!isLocal(uri) || !"GET".equals(request.getMethod())) return missing();
            String path = uri.getPath();
            if ("/".equals(path)) path = "/index.html";
            if (path == null || !path.matches("/[A-Za-z0-9_./-]+")) return missing();
            for (String component : path.substring(1).split("/", -1)) {
                if (component.isEmpty() || ".".equals(component) || "..".equals(component)) return missing();
            }
            try {
                String name = path.substring(1);
                String type = mimeType(name);
                boolean text = type.startsWith("text/") || type.equals("application/json");
                return new WebResourceResponse(type, text ? "UTF-8" : null, 200, "OK",
                        Collections.singletonMap("X-Content-Type-Options", "nosniff"),
                        getAssets().open("game/" + name));
            } catch (IOException absent) {
                return missing();
            }
        }
    }

    private static WebResourceResponse missing() {
        return new WebResourceResponse("text/plain", "UTF-8", 404, "Not Found",
                Collections.emptyMap(), new ByteArrayInputStream("Not found".getBytes(StandardCharsets.UTF_8)));
    }

    private static String mimeType(String name) {
        String ext = name.substring(name.lastIndexOf('.') + 1).toLowerCase(Locale.ROOT);
        switch (ext) {
            case "html": return "text/html";
            case "js": return "text/javascript";
            case "css": return "text/css";
            case "json": return "application/json";
            case "svg": return "image/svg+xml";
            case "webp": return "image/webp";
            case "png": return "image/png";
            case "jpg": return "image/jpeg";
            case "woff": return "font/woff";
            case "wasm": return "application/wasm";
            default: return "application/octet-stream";
        }
    }
}
