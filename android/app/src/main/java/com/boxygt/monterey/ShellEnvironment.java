/*
 * Monterey Terminal - prepares the files and environment for the Monterey shell.
 * Copyright (c) 2026 BoxyGT (comportedboxMPG) - SPDX-License-Identifier: MIT
 */
package com.boxygt.monterey;

import android.content.Context;
import android.system.ErrnoException;
import android.system.Os;
import android.util.Log;

import java.io.File;
import java.io.FileOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.TreeMap;

final class ShellEnvironment {
    private static final String TAG = "Monterey";

    /** Android 10 command search path, matching the shell's built-in default. */
    private static final String SYSTEM_PATH =
        "/product/bin:/apex/com.android.runtime/bin:/apex/com.android.art/bin:"
            + "/system_ext/bin:/system/bin:/system/xbin:/odm/bin:/vendor/bin:/vendor/xbin";

    final File shellBinary;   // .../lib/arm64/libmonterey.so (exec allowed by Android 10 W^X rules)
    final File home;
    final File binDir;
    final File tmpDir;

    ShellEnvironment(Context context) {
        shellBinary = new File(context.getApplicationInfo().nativeLibraryDir, "libmonterey.so");
        home = new File(context.getFilesDir(), "home");
        binDir = new File(context.getFilesDir(), "bin");
        tmpDir = context.getCacheDir();
    }

    /** Creates $HOME, the `monterey` command and the default ~/.montereyrc. */
    void prepare(Context context) throws IOException {
        if (!shellBinary.canExecute())
            throw new IOException("Monterey shell binary is missing or not executable: " + shellBinary);
        mkdirs(home);
        mkdirs(binDir);
        mkdirs(tmpDir);

        // `monterey` on $PATH -> the packaged binary. Recreated every start because the
        // native library directory changes when the app is updated.
        File link = new File(binDir, "monterey");
        //noinspection ResultOfMethodCallIgnored
        link.delete();
        try {
            Os.symlink(shellBinary.getAbsolutePath(), link.getAbsolutePath());
        } catch (ErrnoException e) {
            Log.w(TAG, "could not create " + link, e);
        }

        File rc = new File(home, ".montereyrc");
        if (!rc.exists()) {
            try (InputStream in = context.getAssets().open("montereyrc");
                 OutputStream out = new FileOutputStream(rc)) {
                byte[] buf = new byte[8192];
                int n;
                while ((n = in.read(buf)) > 0) out.write(buf, 0, n);
            }
        }
    }

    String[] environment() {
        // Start from the app process environment (ANDROID_DATA, ANDROID_ROOT,
        // BOOTCLASSPATH, ... so that `am`, `pm`, `cmd` keep working).
        Map<String, String> env = new TreeMap<>(System.getenv());
        env.put("HOME", home.getAbsolutePath());
        env.put("TMPDIR", tmpDir.getAbsolutePath());
        env.put("PATH", binDir.getAbsolutePath() + ":" + SYSTEM_PATH);
        env.put("SHELL", new File(binDir, "monterey").getAbsolutePath());
        env.put("TERM", "xterm-256color");
        env.put("COLORTERM", "truecolor");
        env.put("LANG", "C.UTF-8");
        env.put("MONTEREY_APP", "1");
        env.remove("PS1");
        List<String> out = new ArrayList<>(env.size());
        for (Map.Entry<String, String> e : env.entrySet()) out.add(e.getKey() + "=" + e.getValue());
        return out.toArray(new String[0]);
    }

    private static void mkdirs(File dir) throws IOException {
        if (!dir.isDirectory() && !dir.mkdirs())
            throw new IOException("cannot create " + dir);
    }
}
