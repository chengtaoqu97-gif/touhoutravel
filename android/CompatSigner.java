import com.android.apksig.ApkSigner;
import java.io.File;
import java.security.KeyStore;
import java.security.PrivateKey;
import java.security.cert.X509Certificate;
import java.util.List;

class CompatSigner {
    public static void main(String[] args) throws Exception {
        var password = System.getenv("ANDROID_KEYSTORE_PASSWORD").toCharArray();
        var store = KeyStore.getInstance(new File(args[0]), password);
        var signer = new ApkSigner.SignerConfig.Builder("RELEASE",
                (PrivateKey) store.getKey("touhoutravel", password),
                List.of((X509Certificate) store.getCertificate("touhoutravel"))).build();
        new ApkSigner.Builder(List.of(signer))
                .setInputApk(new File(args[1])).setOutputApk(new File(args[2]))
                .setOtherSignersSignaturesPreserved(true)
                .setV1SigningEnabled(false).setV2SigningEnabled(true)
                .setV3SigningEnabled(false).setV4SigningEnabled(false)
                .setAlignmentPreserved(true).setLibraryPageAlignmentBytes(16384)
                .build().sign();
    }
}
