package cn.com.omnimind.baselib.shizuku;

interface IOmnibotPrivilegedUserService {

    void destroy() = 16777114;

    String execute(String requestJson) = 1;

    oneway void cancel(String requestId) = 2;

    String virtualScreen(String requestJson) = 3;

    // A pipe with one JPEG. Fails with IllegalStateException("code|message").
    ParcelFileDescriptor captureVirtualScreen(int maxSide, int quality) = 4;
}
