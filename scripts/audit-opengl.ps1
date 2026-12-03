$ErrorActionPreference = "Stop"

New-Item -ItemType Directory -Force reports | Out-Null

$source = @'
using System;
using System.Runtime.InteropServices;

public static class GLProbe
{
    [StructLayout(LayoutKind.Sequential)]
    public struct PFD
    {
        public ushort nSize;
        public ushort nVersion;
        public uint dwFlags;
        public byte iPixelType;
        public byte cColorBits;
        public byte cRedBits;
        public byte cRedShift;
        public byte cGreenBits;
        public byte cGreenShift;
        public byte cBlueBits;
        public byte cBlueShift;
        public byte cAlphaBits;
        public byte cAlphaShift;
        public byte cAccumBits;
        public byte cAccumRedBits;
        public byte cAccumGreenBits;
        public byte cAccumBlueBits;
        public byte cAccumAlphaBits;
        public byte cDepthBits;
        public byte cStencilBits;
        public byte cAuxBuffers;
        public byte iLayerType;
        public byte bReserved;
        public uint dwLayerMask;
        public uint dwVisibleMask;
        public uint dwDamageMask;
    }

    [UnmanagedFunctionPointer(CallingConvention.Winapi)]
    private delegate IntPtr CreateContextAttribs(
        IntPtr hdc, IntPtr share, int[] attributes
    );

    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    private static extern IntPtr CreateWindowEx(
        int exStyle, string className, string windowName,
        int style, int x, int y, int width, int height,
        IntPtr parent, IntPtr menu, IntPtr instance, IntPtr param
    );

    [DllImport("user32.dll")]
    private static extern IntPtr GetDC(IntPtr hwnd);

    [DllImport("user32.dll")]
    private static extern int ReleaseDC(IntPtr hwnd, IntPtr hdc);

    [DllImport("user32.dll")]
    private static extern bool DestroyWindow(IntPtr hwnd);

    [DllImport("gdi32.dll")]
    private static extern int ChoosePixelFormat(IntPtr hdc, ref PFD pfd);

    [DllImport("gdi32.dll")]
    private static extern bool SetPixelFormat(
        IntPtr hdc, int format, ref PFD pfd
    );

    [DllImport("opengl32.dll")]
    private static extern IntPtr wglCreateContext(IntPtr hdc);

    [DllImport("opengl32.dll")]
    private static extern bool wglDeleteContext(IntPtr context);

    [DllImport("opengl32.dll")]
    private static extern bool wglMakeCurrent(
        IntPtr hdc, IntPtr context
    );

    [DllImport("opengl32.dll")]
    private static extern IntPtr wglGetProcAddress(string name);

    [DllImport("opengl32.dll")]
    private static extern IntPtr glGetString(uint name);

    private static string GLString(uint name)
    {
        IntPtr ptr = glGetString(name);
        return ptr == IntPtr.Zero
            ? "Unavailable"
            : Marshal.PtrToStringAnsi(ptr);
    }

    public static string Run()
    {
        IntPtr hwnd = IntPtr.Zero;
        IntPtr hdc = IntPtr.Zero;
        IntPtr context = IntPtr.Zero;
        string result = "";

        try
        {
            hwnd = CreateWindowEx(
                0, "STATIC", "OpenGLProbe",
                unchecked((int)0x80000000),
                0, 0, 32, 32,
                IntPtr.Zero, IntPtr.Zero, IntPtr.Zero, IntPtr.Zero
            );

            if (hwnd == IntPtr.Zero)
                throw new Exception("CreateWindowEx failed");

            hdc = GetDC(hwnd);
            if (hdc == IntPtr.Zero)
                throw new Exception("GetDC failed");

            PFD pfd = new PFD();
            pfd.nSize = (ushort)Marshal.SizeOf(typeof(PFD));
            pfd.nVersion = 1;
            pfd.dwFlags = 0x00000004 | 0x00000020;
            pfd.iPixelType = 0;
            pfd.cColorBits = 24;
            pfd.cDepthBits = 24;
            pfd.cStencilBits = 8;
            pfd.iLayerType = 0;

            int pixelFormat = ChoosePixelFormat(hdc, ref pfd);
            if (pixelFormat == 0)
                throw new Exception("ChoosePixelFormat failed");

            if (!SetPixelFormat(hdc, pixelFormat, ref pfd))
                throw new Exception("SetPixelFormat failed");

            context = wglCreateContext(hdc);
            if (context == IntPtr.Zero)
                throw new Exception("wglCreateContext failed");

            if (!wglMakeCurrent(hdc, context))
                throw new Exception("wglMakeCurrent failed");

            result += "===== LEGACY OPENGL CONTEXT =====\r\n";
            result += "Version: " + GLString(0x1F02) + "\r\n";
            result += "Vendor: " + GLString(0x1F00) + "\r\n";
            result += "Renderer: " + GLString(0x1F01) + "\r\n";
            result += "Shading Language: " + GLString(0x8B8C) + "\r\n";

            IntPtr proc = wglGetProcAddress("wglCreateContextAttribsARB");

            if (proc == IntPtr.Zero ||
                proc == new IntPtr(1) ||
                proc == new IntPtr(2) ||
                proc == new IntPtr(3) ||
                proc == new IntPtr(-1))
            {
                result += "\r\nOPENGL_33_RESULT=NOT_AVAILABLE\r\n";
                return result;
            }

            CreateContextAttribs createContext =
                (CreateContextAttribs)Marshal.GetDelegateForFunctionPointer(
                    proc, typeof(CreateContextAttribs)
                );

            int[][] profiles = new int[][]
            {
                new int[] {
                    0x2091, 3, 0x2092, 3,
                    0x9126, 0x00000001, 0
                },
                new int[] {
                    0x2091, 3, 0x2092, 3,
                    0x9126, 0x00000002, 0
                }
            };

            string[] profileNames = {
                "Core Profile", "Compatibility Profile"
            };

            wglMakeCurrent(IntPtr.Zero, IntPtr.Zero);
            wglDeleteContext(context);
            context = IntPtr.Zero;

            for (int i = 0; i < profiles.Length; i++)
            {
                IntPtr testContext = createContext(hdc, IntPtr.Zero, profiles[i]);
                if (testContext == IntPtr.Zero)
                    continue;

                if (!wglMakeCurrent(hdc, testContext))
                {
                    wglDeleteContext(testContext);
                    continue;
                }

                string version = GLString(0x1F02);
                result += "\r\n===== OPENGL 3.3 CONTEXT TEST =====\r\n";
                result += "Requested profile: " + profileNames[i] + "\r\n";
                result += "Reported version: " + version + "\r\n";
                result += "Vendor: " + GLString(0x1F00) + "\r\n";
                result += "Renderer: " + GLString(0x1F01) + "\r\n";
                result += "Shading Language: " + GLString(0x8B8C) + "\r\n";

                wglMakeCurrent(IntPtr.Zero, IntPtr.Zero);
                wglDeleteContext(testContext);

                Version parsed;
                if (Version.TryParse(version.Split(' ')[0], out parsed) &&
                    parsed >= new Version(3, 3))
                    result += "OPENGL_33_RESULT=SUPPORTED\r\n";
                else
                    result += "OPENGL_33_RESULT=UNCONFIRMED\r\n";

                return result;
            }

            result += "\r\nOPENGL_33_RESULT=FAILED\r\n";
            result += "Could not create an OpenGL 3.3 profile context.\r\n";
        }
        catch (Exception ex)
        {
            result += "\r\nOPENGL_33_RESULT=ERROR\r\n";
            result += ex.ToString() + "\r\n";
        }
        finally
        {
            if (context != IntPtr.Zero)
            {
                wglMakeCurrent(IntPtr.Zero, IntPtr.Zero);
                wglDeleteContext(context);
            }

            if (hdc != IntPtr.Zero && hwnd != IntPtr.Zero)
                ReleaseDC(hwnd, hdc);

            if (hwnd != IntPtr.Zero)
                DestroyWindow(hwnd);
        }

        return result;
    }
}
'@

try {
    Add-Type -TypeDefinition $source -Language CSharp
    $result = [GLProbe]::Run()
    $result | Out-File reports/opengl-report.txt -Encoding utf8
    Write-Host $result
}
catch {
    $_ | Out-String |
        Out-File reports/opengl-report.txt -Encoding utf8
    Write-Host "OpenGL probe failed: $_"
}
