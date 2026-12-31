package dev.marctjones.rackettrial;

import android.app.Activity;
import android.content.ClipData;
import android.content.ClipboardManager;
import android.content.res.AssetFileDescriptor;
import android.graphics.Bitmap;
import android.os.Build;
import android.os.Bundle;
import android.os.Handler;
import android.view.View;
import android.view.WindowManager;
import android.widget.Button;
import android.widget.ImageView;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;
import java.io.File;
import java.io.FileOutputStream;
import java.io.InputStream;
import java.io.OutputStream;
import java.nio.ByteBuffer;
import java.nio.file.Files;
import java.util.zip.ZipEntry;
import java.util.zip.ZipInputStream;

/** Unpacks Racket's libraries, starts Racket once on a thread of its own (app.c), and shows the results as they come. */
public class TrialActivity extends Activity {
    static { System.loadLibrary("rackettrial"); }
    static native void start(String files, String cache, String libs, int fd, long[] places);
    static boolean started;
    TextView text; ImageView picture; Button copy;
    final Handler handler = new Handler();

    @Override protected void onCreate(Bundle state) {
        super.onCreate(state);
        getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
        LinearLayout all = new LinearLayout(this);
        all.setOrientation(LinearLayout.VERTICAL); all.setFitsSystemWindows(true); all.setPadding(24, 24, 24, 24);
        copy = new Button(this); copy.setText("Running, please wait"); copy.setEnabled(false);
        copy.setOnClickListener(new View.OnClickListener() { public void onClick(View v) {
            ((ClipboardManager) getSystemService(CLIPBOARD_SERVICE)).setPrimaryClip(ClipData.newPlainText("Racket trial", text.getText()));
            copy.setText("Copied");
        } });
        picture = new ImageView(this); picture.setAdjustViewBounds(true);
        text = new TextView(this); text.setTextSize(12); text.setTextIsSelectable(true);
        LinearLayout inner = new LinearLayout(this); inner.setOrientation(LinearLayout.VERTICAL);
        inner.addView(picture); inner.addView(text);
        ScrollView scroll = new ScrollView(this); scroll.addView(inner);
        all.addView(copy); all.addView(scroll);
        setContentView(all);
        if (!started) {
            started = true;
            new File(getFilesDir(), "results.txt").delete();
            new Thread(new Runnable() { public void run() { begin(); } }).start();
        }
        watch();
    }

    void begin() {
        try {
            long t = System.nanoTime();
            File root = getFilesDir();
            if (!new File(root, "unpacked").exists()) {
                byte[] b = new byte[1 << 16];
                try (ZipInputStream z = new ZipInputStream(getAssets().open("racket.zip"))) {
                    for (ZipEntry e; (e = z.getNextEntry()) != null; ) {
                        File f = new File(root, e.getName());
                        if (!f.getCanonicalPath().startsWith(root.getCanonicalPath() + "/")) throw new Exception("bad name " + f);
                        if (e.isDirectory()) { f.mkdirs(); continue; }
                        f.getParentFile().mkdirs();
                        try (OutputStream o = new FileOutputStream(f)) { for (int n; (n = z.read(b)) > 0; ) o.write(b, 0, n); }
                    }
                }
                new File(root, "unpacked").createNewFile();
            }
            say("phone: " + Build.MANUFACTURER + " " + Build.MODEL + ", Android " + Build.VERSION.RELEASE + ", " + Build.SUPPORTED_ABIS[0]
                + "\nlibraries unpacked in " + (System.nanoTime() - t) / 1000000 + " ms\n");
            // the boot files stay in the package, uncompressed, and are read from there
            long[] places = new long[6]; int fd = -1; String[] names = { "petite.boot", "scheme.boot", "racket.boot" };
            for (int i = 0; i < 3; i++) {
                AssetFileDescriptor d = getAssets().openFd(names[i]);
                places[2 * i] = d.getStartOffset(); places[2 * i + 1] = d.getLength();
                if (i == 0) fd = d.getParcelFileDescriptor().detachFd(); else d.close();
            }
            start(root.getPath(), getCacheDir().getPath(), getApplicationInfo().nativeLibraryDir, fd, places);
        } catch (Throwable e) { say("fail start: " + e + "\n== done\n"); }
    }

    void say(String s) {
        try (FileOutputStream o = new FileOutputStream(new File(getFilesDir(), "results.txt"), true)) { o.write(s.getBytes("UTF-8")); }
        catch (Exception e) { android.util.Log.e("RacketTrial", s, e); }
    }

    void watch() {
        String s = "";
        try { s = new String(Files.readAllBytes(new File(getFilesDir(), "results.txt").toPath()), "UTF-8"); } catch (Exception e) { }
        if (!s.contentEquals(text.getText())) text.setText(s);
        boolean done = s.contains("== done");
        File raw = new File(getFilesDir(), "frame.raw");
        if (done && raw.length() == 800 * 340 * 4) {
            try {
                byte[] p = Files.readAllBytes(raw.toPath());
                for (int i = 0; i < p.length; i += 4) { byte b = p[i]; p[i] = p[i + 2]; p[i + 2] = b; }      // BGRA to RGBA
                Bitmap m = Bitmap.createBitmap(800, 340, Bitmap.Config.ARGB_8888); m.copyPixelsFromBuffer(ByteBuffer.wrap(p)); picture.setImageBitmap(m);
            } catch (Exception e) { }
        }
        if (done) { copy.setText("Copy the results"); copy.setEnabled(true); }
        else handler.postDelayed(new Runnable() { public void run() { watch(); } }, 300);
    }

    @Override protected void onDestroy() { handler.removeCallbacksAndMessages(null); super.onDestroy(); }
}
