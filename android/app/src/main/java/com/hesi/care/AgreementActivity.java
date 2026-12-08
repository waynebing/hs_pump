package com.hesi.care;

import android.content.Intent;
import android.graphics.Bitmap;
import android.net.http.SslError;
import android.os.Bundle;
import android.os.PersistableBundle;
import android.util.Log;
import android.view.KeyEvent;
import android.view.View;
import android.webkit.SslErrorHandler;
import android.webkit.WebResourceError;
import android.webkit.WebResourceRequest;
import android.webkit.WebResourceResponse;
import android.webkit.WebSettings;
import android.webkit.WebView;
import android.webkit.WebViewClient;
import android.widget.Button;
import android.widget.TextView;

import androidx.annotation.Nullable;
import androidx.appcompat.app.AppCompatActivity;

import com.gyf.immersionbar.BarHide;
import com.gyf.immersionbar.ImmersionBar;
import com.hesi.care.login.LoginChannel;
import com.hesi.ecare.ecare_health_flutter.R;

public class AgreementActivity extends AppCompatActivity {
    private final String TAG = getClass().getName();

    private Button backBtn;
    private TextView titleTv;
    private WebView mWebView;
    private String url;
    private String title;

    @Override
    protected void onCreate(@Nullable Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        setContentView(R.layout.activity_agreement);
        ImmersionBar.with(this)
                .statusBarDarkFont(true)
                .hideBar(BarHide.FLAG_HIDE_NAVIGATION_BAR)
                .init();
        backBtn = findViewById(R.id.btn_back);
        titleTv = findViewById(R.id.tv_title);
        mWebView = findViewById(R.id.web_view);
        backBtn.setOnClickListener(v -> {
            if(mWebView.canGoBack()) {
                mWebView.goBack();
            } else {
                finish();
            }
        });
        Intent intent = getIntent();
        url = intent.getStringExtra(LoginChannel.urlKey);
        title = intent.getStringExtra(LoginChannel.titleKey);
        titleTv.setText(title);
        initWebView();
    }

    private void initWebView() {
        mWebView.setBackgroundColor(getResources().getColor(R.color.white));

        WebSettings webSettings = mWebView.getSettings();
        webSettings.setSavePassword(false);
        webSettings.setSaveFormData(false);
        webSettings.setJavaScriptEnabled(true);
        webSettings.setSupportZoom(false);
        webSettings.setCacheMode(WebSettings.LOAD_NO_CACHE);
        webSettings.setSupportMultipleWindows(true);

        // 可以访问网络资源
        webSettings.setAllowUniversalAccessFromFileURLs(true);
        mWebView.setWebViewClient(new WebViewClient() {

            @Override
            public void onScaleChanged(WebView view, float oldScale, float newScale) {
                super.onScaleChanged(view, oldScale, newScale);
            }

            @Override
            public void onPageStarted(WebView view, String url, Bitmap favicon) {
                super.onPageStarted(view, url, favicon);
            }

            @Override
            public boolean shouldOverrideUrlLoading(final WebView view, final String url) {
                return super.shouldOverrideUrlLoading(view, url);
            }

            @Override
            public void onPageFinished(WebView view, String url) {
                super.onPageFinished(view, url);
            }

            @Override
            public void onReceivedError(WebView view, WebResourceRequest request, WebResourceError error)
            {
                super.onReceivedError(view, request, error);
                Log.e(TAG, " onReceivedError1...... error" +error.toString() +"0=="+request.toString());

            }

            @Override
            public void onReceivedError(WebView view, int errorCode, String description, String failingUrl)
            {
                super.onReceivedError(view, errorCode, description, failingUrl);
                Log.e(TAG, " onReceivedError2...... error" +errorCode +" description =="+description +" failingUrl =="+failingUrl );
            }

            @Override
            public void onReceivedHttpError(WebView view, WebResourceRequest request, WebResourceResponse errorResponse)
            {
                super.onReceivedHttpError(view, request, errorResponse);
                Log.e(TAG, " ...... onReceivedHttpError" +errorResponse.toString() +" request =="+request.toString());
            }

            @Override
            public void onReceivedSslError(WebView view, SslErrorHandler handler, SslError error)
            {
                super.onReceivedSslError(view, handler, error);
                Log.e(TAG, " ...... onReceivedSslError" +error.toString());
            }
        });
        mWebView.setOnKeyListener((v, keyCode, event) -> {
            if ((keyCode == KeyEvent.KEYCODE_BACK) && mWebView.canGoBack()) {
                mWebView.goBack();
                return true;
            }

            return false;
        });
        mWebView.loadUrl(url);
    }
}
