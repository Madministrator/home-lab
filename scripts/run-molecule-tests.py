"""Run every Molecule scenario found in the repository's Ansible roles."""

from pathlib import Path
import subprocess
import sys


def main() -> int:
    roles_dir = Path(__file__).resolve().parent.parent / "ansible" / "roles"
    if not roles_dir.is_dir():
        print(f"Ansible roles directory not found: {roles_dir}", file=sys.stderr)
        return 1

    roles = sorted(
        role_dir
        for role_dir in roles_dir.iterdir()
        if role_dir.is_dir()
        and (role_dir / "molecule").is_dir()
        and any(
            scenario_dir.is_dir() and (scenario_dir / "molecule.yml").is_file()
            for scenario_dir in (role_dir / "molecule").iterdir()
        )
    )
    if not roles:
        print(f"No Molecule scenarios found under {roles_dir}", file=sys.stderr)
        return 1

    failures: list[tuple[str, int]] = []
    for role_dir in roles:
        print(f"\n== Running Molecule scenarios for {role_dir.name} ==", flush=True)
        # Inherit the terminal streams so Molecule can detect TTY color support.
        result = subprocess.run(
            [sys.executable, "-m", "molecule", "test", "--all"],
            cwd=role_dir,
            check=False,
        )
        if result.returncode != 0:
            failures.append((role_dir.name, result.returncode))

    if failures:
        print("\nMolecule tests failed:", file=sys.stderr)
        for role_name, return_code in failures:
            print(f"  {role_name} (exit code {return_code})", file=sys.stderr)
        return 1

    print(f"\nMolecule tests passed for {len(roles)} role(s).")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
