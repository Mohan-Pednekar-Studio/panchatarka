package com.mohanpednekar.panchatarka;

import android.app.Activity;
import android.os.Bundle;
import android.view.Gravity;
import android.widget.LinearLayout;
import android.widget.TextView;

public final class MainActivity extends Activity {
    @Override public void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        LinearLayout content = new LinearLayout(this);
        content.setOrientation(LinearLayout.VERTICAL);
        content.setGravity(Gravity.CENTER);
        TextView title = new TextView(this);
        title.setText(R.string.scaffold_title);
        title.setGravity(Gravity.CENTER);
        title.setTextSize(30);
        TextView status = new TextView(this);
        status.setText(R.string.scaffold_status);
        content.addView(title);
        content.addView(status);
        setContentView(content);
    }
}
