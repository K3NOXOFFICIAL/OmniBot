#!/usr/bin/env python3
"""Execute the real host wrapper against a PRoot signal/stdio contract fixture."""
import os, re, signal, subprocess, sys, tempfile, unittest, selectors
from pathlib import Path

SCRIPT=Path(__file__).resolve().parents[1]/'ReTerminal/core/main/src/main/assets/init-host.sh'
INIT=SCRIPT.with_name('init.sh')

def restore_host_signals():
    # JVM test workers can pass ignored or blocked signals to subprocesses.
    # Give the host shell its normal launch state so its traps can be tested.
    signals = (signal.SIGHUP, signal.SIGINT, signal.SIGQUIT, signal.SIGTERM)
    for sig in signals:
        signal.signal(sig, signal.SIG_DFL)
    signal.pthread_sigmask(signal.SIG_UNBLOCK, signals)

class HostStopTest(unittest.TestCase):
    def test_stop_reaches_runtime_cleanup_and_preserves_stdin(self):
        self.run_contract(cancel=True)

    def test_nonzero_exit_and_stdin_are_preserved(self):
        self.run_contract(cancel=False)

    def test_maintenance_launch_preserves_existing_runtime_stdio(self):
        self.run_contract(cancel=False, maintenance=True)

    def test_seccomp_compat_flag_exports_proot_no_seccomp(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            for name in ['local/alpine/bin/sh', 'local/alpine/etc/os-release', 'local/alpine/.omnibot-rootfs-ready']:
                path = root / name
                path.parent.mkdir(parents=True, exist_ok=True)
                path.touch()
            linker = root / 'linker'
            linker.write_text('#!' + sys.executable + '\n' + 'import os; print("PROOT_NO_SECCOMP=" + os.environ.get("PROOT_NO_SECCOMP", ""))\n')
            linker.chmod(0o755)
            env = {
                **os.environ,
                'PREFIX': directory,
                'LINKER': str(linker),
                'OMNIBOT_TERMINAL_DISTRIBUTION': 'alpine',
                'OMNIBOT_HOST_WORKSPACE': '',
                'OMNIBOT_MT_STORAGE_HOST': '',
                'SECCOMP': '1',
            }
            env.pop('PROOT_NO_SECCOMP', None)
            result = subprocess.run(
                ['/bin/sh', str(SCRIPT)],
                env=env,
                capture_output=True,
                text=True,
                timeout=3,
                preexec_fn=restore_host_signals,
            )
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertEqual(result.stdout.strip(), 'PROOT_NO_SECCOMP=1')

    def test_maintenance_never_initializes_missing_or_incomplete_rootfs(self):
        for distribution in ('alpine', 'ubuntu'):
            for incomplete in (False, True):
                with self.subTest(distribution=distribution, incomplete=incomplete):
                    with tempfile.TemporaryDirectory() as directory:
                        root = Path(directory)
                        archive = root / 'files' / f'{distribution}.tar.gz'
                        archive.parent.mkdir(parents=True)
                        archive.write_bytes(b'archive must not be extracted')
                        rootfs = root / 'local' / distribution
                        if incomplete:
                            # A stale ready marker must not authorize reset or extraction.
                            for name in ('bin/sh', '.omnibot-rootfs-ready', 'root/history', 'etc/user-config'):
                                target = rootfs / name
                                target.parent.mkdir(parents=True, exist_ok=True)
                                target.write_text('preserve this existing file')

                        def snapshot():
                            return {
                                str(path.relative_to(root)): path.read_bytes() if path.is_file() else None
                                for path in root.rglob('*')
                            }

                        before = snapshot()
                        result = subprocess.run(
                            ['/bin/sh', str(SCRIPT)],
                            env={**os.environ, 'PREFIX': directory,
                                 'OMNIBOT_TERMINAL_DISTRIBUTION': distribution,
                                 'OMNIBOT_TERMINAL_NO_INSTALL': '1'},
                            capture_output=True, text=True, timeout=3,
                            preexec_fn=restore_host_signals,
                        )
                        self.assertNotEqual(result.returncode, 0)
                        self.assertIn('maintenance requires an installed', result.stderr)
                        self.assertEqual(before, snapshot(), 'Maintenance changed an unavailable rootfs')

    def launch_arguments(self, directory, **overrides):
        """Run the host wrapper with a linker that prints the PRoot command it receives."""
        root = Path(directory)
        for name in ('bin/sh', 'etc/os-release', '.omnibot-rootfs-ready'):
            path = root / 'local/alpine' / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.touch()
        linker = root / 'linker'
        linker.write_text('#!/bin/sh\nprintf "%s\\n" "$@"\n')
        linker.chmod(0o755)
        env = {**os.environ, 'PREFIX': directory, 'LINKER': str(linker),
               'OMNIBOT_TERMINAL_DISTRIBUTION': 'alpine', **overrides}
        result = subprocess.run(['/bin/sh', str(SCRIPT)], env=env, capture_output=True,
                                text=True, timeout=5, preexec_fn=restore_host_signals)
        self.assertEqual(result.returncode, 0, result.stderr)
        return result.stdout.splitlines()

    def binds(self, directory, **overrides):
        arguments = self.launch_arguments(directory, **overrides)
        return [value for flag, value in zip(arguments, arguments[1:]) if flag == '-b']

    def test_every_mount_is_bound_once(self):
        with tempfile.TemporaryDirectory() as directory:
            binds = self.binds(directory, OMNIBOT_HOST_WORKSPACE=directory + '/workspace')
            self.assertIn(directory, binds)
            self.assertEqual(sorted(set(binds)), sorted(binds))

    def test_phone_folder_settings_select_only_phone_mounts(self):
        with tempfile.TemporaryDirectory() as directory:
            shared = Path(directory, 'shared')
            shared.mkdir()
            workspace = directory + '/workspace'
            phone = {'/sdcard', '/storage', f'{shared}:/mnt/mt', f'{shared}:/mt'}
            base = {'OMNIBOT_HOST_WORKSPACE': workspace, 'OMNIBOT_MT_STORAGE_HOST': str(shared)}
            default = set(self.binds(directory, **base))
            self.assertLessEqual(phone | {f'{workspace}:/workspace', '/data', directory}, default)
            for sdcard, storage, hidden in (
                ('1', '1', set()),
                ('0', '1', phone - {'/storage'}),
                ('1', '0', {'/storage'}),
                ('0', '0', phone),
            ):
                with self.subTest(sdcard=sdcard, storage=storage):
                    binds = set(self.binds(directory, OMNIBOT_MOUNT_SDCARD=sdcard,
                                           OMNIBOT_MOUNT_STORAGE=storage, **base))
                    self.assertEqual(default - binds, hidden)
                    self.assertLessEqual(binds, default)

    def package_check(self, distribution, absent=(), installed=()):
        """Run init.sh's startup check on a fake rootfs; return the package commands it ran."""
        source = INIT.read_text()
        start = source.index('if [ "$HEADLESS_MODE" != "1" ] && [ "$#" -eq 0 ]; then')
        block = source[start:source.index('#fix linker warning')]
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            entries = re.findall(r'([a-z-]+):(/[^ ;]+)', '\n'.join(
                line for line in block.splitlines() if 'for entry in' in line))
            for package, file in entries:
                if package not in absent:
                    path = root / file.lstrip('/')
                    path.parent.mkdir(parents=True, exist_ok=True)
                    path.touch()
            block = re.sub(r'(for entry in .*)', lambda m: m[0].replace(':/', f':{root}/'), block)
            stubs = root / 'stubs'
            stubs.mkdir()
            log = root / 'log'
            log.touch()
            known = ' '.join(installed)
            for name in ('apk', 'dpkg-query', 'apt-get'):
                stub = stubs / name
                stub.write_text(f'''#!/bin/sh
echo "{name} $*" >> "{log}"
for last; do :; done
case "{name} $1" in
  "apk info") case " {known} " in *" $last "*) exit 0 ;; *) exit 1 ;; esac ;;
  dpkg-query*) case " {known} " in *" $last "*) echo "install ok installed" ;; *) exit 1 ;; esac ;;
esac
''')
                stub.chmod(0o755)
            result = subprocess.run(
                ['/bin/sh', '-c', 'set -e\n' + block],
                env={'PATH': f'{stubs}:{os.environ["PATH"]}', 'HEADLESS_MODE': '0',
                     'TERMINAL_DISTRIBUTION': distribution},
                capture_output=True, text=True, timeout=5)
            self.assertEqual(result.returncode, 0, result.stderr)
            return log.read_text().splitlines()

    def test_satisfied_rootfs_starts_without_package_queries(self):
        for distribution in ('alpine', 'ubuntu'):
            with self.subTest(distribution=distribution):
                self.assertEqual(self.package_check(distribution), [])

    def test_removed_package_is_reinstalled(self):
        self.assertEqual(self.package_check('alpine', absent=['nano']),
                         ['apk info -e nano', 'apk --wait 300 add --no-cache nano'])
        self.assertEqual(self.package_check('ubuntu', absent=['nano'])[1:],
                         ['apt-get update', 'apt-get install -y --no-install-recommends nano'])

    def test_package_with_moved_file_is_not_reinstalled(self):
        self.assertEqual(self.package_check('alpine', absent=['glib'], installed=['glib']),
                         ['apk info -e glib'])

    def run_contract(self, cancel, maintenance=False):
        with tempfile.TemporaryDirectory() as directory:
            root=Path(directory)
            for name in ['local/alpine/bin/sh','local/alpine/etc/os-release','local/alpine/.omnibot-rootfs-ready']:
                path=root/name; path.parent.mkdir(parents=True,exist_ok=True); path.touch()
            linker=root/'linker'
            linker.write_text('#!'+sys.executable+'\n'+'''import os, signal, subprocess, sys, time
child=subprocess.Popen([sys.executable,'-c','import time; time.sleep(60)'])
def cleanup(*args):
    child.kill(); child.wait(); sys.exit(0)
signal.signal(signal.SIGTERM, signal.SIG_IGN)
signal.signal(signal.SIGQUIT, cleanup)
print(str(os.getpid())+' '+str(child.pid), flush=True)
line=sys.stdin.readline()
print('STDIN:'+line.strip(), flush=True)
if line.strip() == 'EXIT7':
    child.kill(); child.wait(); sys.exit(7)
while True: time.sleep(.1)
''')
            linker.chmod(0o755)
            process=subprocess.Popen(['/bin/sh',str(SCRIPT)],env={**os.environ,'PREFIX':directory,'LINKER':str(linker),'OMNIBOT_TERMINAL_DISTRIBUTION':'alpine','OMNIBOT_TERMINAL_NO_INSTALL':'1' if maintenance else '0','OMNIBOT_HOST_WORKSPACE':'','OMNIBOT_MT_STORAGE_HOST':''},stdin=subprocess.PIPE,stdout=subprocess.PIPE,stderr=subprocess.PIPE,text=True,bufsize=1,preexec_fn=restore_host_signals)
            runtime=None
            def line():
                with selectors.DefaultSelector() as ready:
                    ready.register(process.stdout,selectors.EVENT_READ)
                    self.assertTrue(ready.select(3),'Wrapper did not produce expected output')
                    return process.stdout.readline().strip()
            try:
                runtime, child=map(int,line().split())
                message='PING' if cancel else 'EXIT7'
                process.stdin.write(message+'\n'); process.stdin.flush()
                self.assertEqual(line(),'STDIN:'+message,'Background launch lost stdin')
                if cancel: process.terminate()
                try: process.wait(timeout=3)
                except subprocess.TimeoutExpired: self.fail('Host TERM did not reach PRoot cleanup')
                self.assertEqual(process.returncode,130 if cancel else 7)
                with self.assertRaises(ProcessLookupError): os.kill(child,0)
            finally:
                if runtime:
                    try: os.kill(runtime,signal.SIGQUIT)
                    except ProcessLookupError: pass
                try: process.wait(timeout=3)
                except subprocess.TimeoutExpired: process.kill(); process.wait()
                for stream in (process.stdin,process.stdout,process.stderr):stream.close()

if __name__=='__main__':unittest.main()
