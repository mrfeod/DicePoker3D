"""Build a Godot 4.5.1 desktop template from a clean engine checkout."""
import subprocess
import sys

# Runtime dependencies: Jolt, GDScript, Betina (Latin/Cyrillic), the SVG fuse,
# WebP-compressed Godot textures and the original Ogg Vorbis soundtrack.
MODULES = ('gdscript', 'jolt_physics', 'freetype', 'text_server_fb', 'svg',
           'webp', 'ogg', 'vorbis')
PLATFORMS = {
    'macos': ['arch=arm64', 'lto=thin'],
    'linuxbsd': ['arch=x86_64', 'use_llvm=yes', 'linker=lld', 'lto=thin'],
    'windows': ['arch=x86_64', 'use_mingw=yes', 'use_llvm=yes', 'lto=thin'],
}

if __name__ == '__main__':
    platform, source, jobs = sys.argv[1:]
    subprocess.run([
        'scons', '-j' + jobs, 'platform=' + platform, 'target=template_release',
        'production=yes', 'optimize=size', 'debug_symbols=no',
        'opengl3=yes', 'vulkan=no', 'metal=no', 'd3d12=no',
        'disable_xr=yes', 'disable_advanced_gui=yes', 'disable_physics_2d=yes',
        'disable_navigation_2d=yes', 'disable_navigation_3d=yes',
        'brotli=no', 'modules_enabled_by_default=no',
        *(f'module_{name}_enabled=yes' for name in MODULES),
        *PLATFORMS[platform],
    ], cwd=source, check=True)
