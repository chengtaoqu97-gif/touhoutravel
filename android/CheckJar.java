import java.nio.file.*;
import java.util.jar.*;
import java.io.OutputStream;
import java.security.MessageDigest;
import java.util.HexFormat;

/** Check the signer as seen by a sequential reader, without opening the ZIP directory. */
class CheckJar {
    public static void main(String[] args) throws Exception {
        try (var jar = new JarInputStream(Files.newInputStream(Path.of(args[0])), true)) {
            if (jar.getManifest() == null) throw new SecurityException("No leading JAR manifest");
            int count = 0;
            boolean manifest = false;
            for (JarEntry entry; (entry = jar.getNextJarEntry()) != null;) {
                jar.transferTo(OutputStream.nullOutputStream());
                if (entry.isDirectory() || entry.getName().startsWith("META-INF/")) continue;
                var chain = entry.getCertificates();
                if (chain == null || !HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256")
                        .digest(chain[0].getEncoded())).equals(args[1]))
                    throw new SecurityException("Missing or unexpected signer on " + entry.getName());
                manifest |= entry.getName().equals("AndroidManifest.xml");
                count++;
            }
            if (!manifest) throw new SecurityException("Missing AndroidManifest.xml");
            System.out.println("Streaming verification passed for " + count + " entries");
        }
    }
}
