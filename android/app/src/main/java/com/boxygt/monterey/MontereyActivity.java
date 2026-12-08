/*
 * Monterey Terminal - a terminal window for the Monterey shell on Meta Quest.
 * Copyright (c) 2026 BoxyGT (comportedboxMPG) - SPDX-License-Identifier: MIT
 *
 * Terminal emulation and the pty come from Termux's terminal-view /
 * terminal-emulator libraries (Apache-2.0).
 */
package com.boxygt.monterey;

import android.app.Activity;
import android.content.ClipData;
import android.content.ClipboardManager;
import android.content.Context;
import android.content.pm.PackageManager;
import android.Manifest;
import android.graphics.Typeface;
import android.os.Bundle;
import android.util.Log;
import android.util.TypedValue;
import android.view.Gravity;
import android.view.KeyEvent;
import android.view.MotionEvent;
import android.view.View;
import android.view.inputmethod.InputMethodManager;
import android.widget.Button;
import android.widget.LinearLayout;
import android.widget.Toast;

import com.termux.terminal.KeyHandler;
import com.termux.terminal.TerminalSession;
import com.termux.terminal.TerminalSessionClient;
import com.termux.view.TerminalView;
import com.termux.view.TerminalViewClient;

import java.util.ArrayList;
import java.util.List;

public final class MontereyActivity extends Activity
        implements TerminalViewClient, TerminalSessionClient {

    private static final String TAG = "Monterey";
    private static final int TRANSCRIPT_ROWS = 4000;
    private static final int MIN_FONT_SP = 8, MAX_FONT_SP = 40, DEFAULT_FONT_SP = 14;

    /** Survives activity re-creation (panel resizes etc.) while the process lives. */
    private static TerminalSession sSession;

    private TerminalView mTerminalView;
    private float mFontSp = DEFAULT_FONT_SP;
    private boolean mCtrl, mAlt;
    private Button mCtrlButton, mAltButton;

    // ------------------------------------------------------------------ lifecycle

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        setContentView(R.layout.activity_monterey);

        mTerminalView = findViewById(R.id.terminal_view);
        mTerminalView.setTerminalViewClient(this);
        applyFontSize();   // creates the renderer; must come before setTypeface()
        mTerminalView.setTypeface(Typeface.MONOSPACE);
        mTerminalView.setKeepScreenOn(true);

        buildExtraKeys(findViewById(R.id.extra_keys));

        if (sSession == null || !sSession.isRunning()) {
            sSession = startShell();
            if (sSession == null) return;
        }
        sSession.updateTerminalSessionClient(this);
        mTerminalView.attachSession(sSession);
        mTerminalView.requestFocus();
    }

    @Override
    protected void onResume() {
        super.onResume();
        requestStorageOnce();
        mTerminalView.onScreenUpdated();
        mTerminalView.requestFocus();
    }

    private TerminalSession startShell() {
        ShellEnvironment env = new ShellEnvironment(this);
        try {
            env.prepare(this);
        } catch (Exception e) {
            Log.e(TAG, "cannot prepare shell", e);
            Toast.makeText(this, "Monterey: " + e.getMessage(), Toast.LENGTH_LONG).show();
            finish();
            return null;
        }
        // argv[0] = "monterey": an interactive, non-login Monterey shell, started in "/"
        // so the first prompt is "monterey:/ $" (HOME still holds history and rc).
        return new TerminalSession(env.shellBinary.getAbsolutePath(), "/",
            new String[]{"monterey"}, env.environment(), TRANSCRIPT_ROWS, this);
    }

    private boolean mAskingStorage;

    /** Ask for /sdcard access until the user answers; the shell works either way. */
    private void requestStorageOnce() {
        if (mAskingStorage || isFinishing()) return;
        if (checkSelfPermission(Manifest.permission.WRITE_EXTERNAL_STORAGE) == PackageManager.PERMISSION_GRANTED)
            return;
        if (getPreferences(MODE_PRIVATE).getBoolean("storage_answered", false)) return;
        mAskingStorage = true;
        requestPermissions(new String[]{Manifest.permission.READ_EXTERNAL_STORAGE,
            Manifest.permission.WRITE_EXTERNAL_STORAGE}, 1);
    }

    @Override
    public void onRequestPermissionsResult(int requestCode, String[] permissions, int[] results) {
        mAskingStorage = false;
        if (results.length > 0)   // empty = dialog was cancelled without an answer
            getPreferences(MODE_PRIVATE).edit().putBoolean("storage_answered", true).apply();
    }

    private void applyFontSize() {
        int px = Math.round(TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_SP, mFontSp,
            getResources().getDisplayMetrics()));
        mTerminalView.setTextSize(px);
    }

    private void showKeyboard() {
        mTerminalView.requestFocus();
        InputMethodManager imm = (InputMethodManager) getSystemService(Context.INPUT_METHOD_SERVICE);
        if (imm != null) imm.showSoftInput(mTerminalView, InputMethodManager.SHOW_IMPLICIT);
    }

    private void toggleKeyboard() {
        InputMethodManager imm = (InputMethodManager) getSystemService(Context.INPUT_METHOD_SERVICE);
        if (imm != null) imm.toggleSoftInput(InputMethodManager.SHOW_FORCED, 0);
        mTerminalView.requestFocus();
    }

    // ------------------------------------------------------------------ extra keys
    // The Quest's virtual keyboard has no Ctrl, Esc, Tab or arrow keys.

    private static final class Key {
        final String label; final int keyCode; final String text;
        Key(String label, int keyCode, String text) { this.label = label; this.keyCode = keyCode; this.text = text; }
    }

    private void buildExtraKeys(LinearLayout row) {
        List<Key> keys = new ArrayList<>();
        keys.add(new Key("ESC", KeyEvent.KEYCODE_ESCAPE, null));
        keys.add(new Key("TAB", KeyEvent.KEYCODE_TAB, null));
        keys.add(new Key("CTRL", 0, null));
        keys.add(new Key("ALT", 0, null));
        keys.add(new Key("←", KeyEvent.KEYCODE_DPAD_LEFT, null));
        keys.add(new Key("↓", KeyEvent.KEYCODE_DPAD_DOWN, null));
        keys.add(new Key("↑", KeyEvent.KEYCODE_DPAD_UP, null));
        keys.add(new Key("→", KeyEvent.KEYCODE_DPAD_RIGHT, null));
        keys.add(new Key("HOME", KeyEvent.KEYCODE_MOVE_HOME, null));
        keys.add(new Key("END", KeyEvent.KEYCODE_MOVE_END, null));
        keys.add(new Key("PGUP", KeyEvent.KEYCODE_PAGE_UP, null));
        keys.add(new Key("PGDN", KeyEvent.KEYCODE_PAGE_DOWN, null));
        keys.add(new Key("^C", 0, "\u0003"));
        for (String s : new String[]{"-", "/", "|", "~", "$", "*", "&", ">", "<", "\""})
            keys.add(new Key(s, 0, s));
        keys.add(new Key("A−", 0, null));
        keys.add(new Key("A+", 0, null));
        keys.add(new Key("⌨", 0, null));   // keyboard

        int h = dp(40), minW = dp(48), m = dp(2);
        for (Key k : keys) {
            Button b = new Button(this);
            b.setText(k.label);
            b.setAllCaps(false);
            b.setTextSize(TypedValue.COMPLEX_UNIT_SP, 14);
            b.setTextColor(getColor(R.color.key_text));
            b.setBackgroundColor(getColor(R.color.key_background));
            b.setGravity(Gravity.CENTER);
            b.setMinWidth(minW);
            b.setMinimumWidth(minW);
            b.setPadding(dp(8), 0, dp(8), 0);
            b.setFocusable(false);   // keep keyboard focus on the terminal
            LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.WRAP_CONTENT, h);
            lp.setMargins(m, m, m, m);
            b.setOnClickListener(v -> onExtraKey(k, (Button) v));
            if (k.label.equals("CTRL")) mCtrlButton = b;
            if (k.label.equals("ALT")) mAltButton = b;
            row.addView(b, lp);
        }
    }

    private void onExtraKey(Key k, Button b) {
        switch (k.label) {
            case "CTRL": mCtrl = !mCtrl; refreshModifierButtons(); return;
            case "ALT": mAlt = !mAlt; refreshModifierButtons(); return;
            case "A−": changeFont(-1); return;
            case "A+": changeFont(+1); return;
            case "⌨": toggleKeyboard(); return;
            default: break;
        }
        if (sSession == null) return;
        if (k.keyCode != 0) {
            int mod = 0;
            if (readControlKey()) mod |= KeyHandler.KEYMOD_CTRL;
            if (readAltKey()) mod |= KeyHandler.KEYMOD_ALT;
            mTerminalView.handleKeyCode(k.keyCode, mod);
        } else if (k.text != null) {
            if (k.text.length() == 1 && k.text.charAt(0) < 0x20) {
                sSession.write(k.text);
            } else {
                boolean ctrl = readControlKey(), alt = readAltKey();
                k.text.codePoints().forEach(cp -> mTerminalView.inputCodePoint(cp, ctrl, alt));
            }
        }
    }

    private void refreshModifierButtons() {
        if (mCtrlButton != null)
            mCtrlButton.setBackgroundColor(getColor(mCtrl ? R.color.key_active : R.color.key_background));
        if (mAltButton != null)
            mAltButton.setBackgroundColor(getColor(mAlt ? R.color.key_active : R.color.key_background));
    }

    private void changeFont(int delta) {
        mFontSp = Math.max(MIN_FONT_SP, Math.min(MAX_FONT_SP, mFontSp + delta));
        applyFontSize();
    }

    private int dp(int v) {
        return Math.round(TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_DIP, v,
            getResources().getDisplayMetrics()));
    }

    // ------------------------------------------------------------------ TerminalViewClient

    @Override public float onScale(float scale) {
        if (scale < 0.9f || scale > 1.1f) {
            changeFont(scale > 1f ? 1 : -1);
            return 1.0f;
        }
        return scale;
    }

    @Override public void onSingleTapUp(MotionEvent e) { showKeyboard(); }
    @Override public boolean shouldBackButtonBeMappedToEscape() { return false; }
    @Override public boolean shouldEnforceCharBasedInput() { return true; }
    @Override public boolean shouldUseCtrlSpaceWorkaround() { return false; }
    @Override public boolean isTerminalViewSelected() { return true; }
    @Override public void copyModeChanged(boolean copyMode) { }
    @Override public boolean onKeyDown(int keyCode, KeyEvent e, TerminalSession session) { return false; }
    @Override public boolean onKeyUp(int keyCode, KeyEvent e) { return false; }
    @Override public boolean onLongPress(MotionEvent event) { return false; }

    /** Sticky CTRL/ALT from the extra-keys row apply to the next key only. */
    @Override public boolean readControlKey() {
        boolean v = mCtrl;
        if (v) { mCtrl = false; runOnUiThread(this::refreshModifierButtons); }
        return v;
    }

    @Override public boolean readAltKey() {
        boolean v = mAlt;
        if (v) { mAlt = false; runOnUiThread(this::refreshModifierButtons); }
        return v;
    }

    @Override public boolean readShiftKey() { return false; }
    @Override public boolean readFnKey() { return false; }
    @Override public boolean onCodePoint(int codePoint, boolean ctrlDown, TerminalSession session) { return false; }
    @Override public void onEmulatorSet() { mTerminalView.setTerminalCursorBlinkerState(true, true); }

    // ------------------------------------------------------------------ TerminalSessionClient

    @Override public void onTextChanged(TerminalSession changedSession) { mTerminalView.onScreenUpdated(); }
    @Override public void onTitleChanged(TerminalSession changedSession) { }

    @Override public void onSessionFinished(TerminalSession finishedSession) {
        // `exit` or Ctrl+D closes the window, like closing a terminal tab.
        if (finishedSession == sSession) sSession = null;
        finishAndRemoveTask();
    }

    @Override public void onCopyTextToClipboard(TerminalSession session, String text) {
        ClipboardManager cm = (ClipboardManager) getSystemService(Context.CLIPBOARD_SERVICE);
        if (cm != null) cm.setPrimaryClip(ClipData.newPlainText("Monterey", text));
    }

    @Override public void onPasteTextFromClipboard(TerminalSession session) {
        ClipboardManager cm = (ClipboardManager) getSystemService(Context.CLIPBOARD_SERVICE);
        if (cm == null || !cm.hasPrimaryClip() || session == null) return;
        ClipData clip = cm.getPrimaryClip();
        if (clip == null || clip.getItemCount() == 0) return;
        CharSequence text = clip.getItemAt(0).coerceToText(this);
        if (text != null) session.getEmulator().paste(text.toString());
    }

    @Override public void onBell(TerminalSession session) { }
    @Override public void onColorsChanged(TerminalSession session) { mTerminalView.invalidate(); }
    @Override public void onTerminalCursorStateChange(boolean state) { }
    @Override public Integer getTerminalCursorStyle() { return null; }

    // ------------------------------------------------------------------ logging (both interfaces)

    @Override public void logError(String tag, String message) { Log.e(tag, message); }
    @Override public void logWarn(String tag, String message) { Log.w(tag, message); }
    @Override public void logInfo(String tag, String message) { }
    @Override public void logDebug(String tag, String message) { }
    @Override public void logVerbose(String tag, String message) { }
    @Override public void logStackTraceWithMessage(String tag, String message, Exception e) { Log.e(tag, message, e); }
    @Override public void logStackTrace(String tag, Exception e) { Log.e(tag, "error", e); }
}
