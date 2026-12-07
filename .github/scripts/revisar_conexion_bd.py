"""Revisa el secreto SUPABASE_DB_URL antes del respaldo y prueba la conexión.

Lo usa .github/workflows/respaldo.yml. Si algo está mal, la ejecución falla en
este primer paso con un mensaje que dice qué corregir, en lugar del error
genérico de la CLI de Supabase. Nunca imprime la contraseña.
"""

import os
import re
import subprocess
import sys
from urllib.parse import unquote, urlsplit

REINICIAR = (
    "Restablécela en Supabase → Project Settings → Database → «Reset database password», "
    "usando solo letras y números, y actualiza el secreto SUPABASE_DB_URL."
)


def revisar_cadena(url: str) -> dict:
    """Devuelve los datos de conexión o lanza ValueError con lo que hay que corregir."""
    url = url.strip()
    if not url:
        raise ValueError("Falta el secreto SUPABASE_DB_URL (Settings → Secrets and variables → Actions).")
    if "your-password" in url.lower():
        raise ValueError(
            "SUPABASE_DB_URL todavía dice [YOUR-PASSWORD]: reemplaza ese texto, con los corchetes, "
            "por la contraseña de la base de datos."
        )
    credenciales = url.split("://", 1)[-1].rsplit("@", 1)[0]
    if "[" in credenciales or "]" in credenciales:
        raise ValueError("La contraseña quedó entre corchetes [ ]: quítalos, la contraseña va sola.")
    try:
        partes = urlsplit(url)
        puerto = partes.port
    except ValueError:
        raise ValueError(
            "SUPABASE_DB_URL está mal formada. Si la contraseña tiene símbolos como @ : / # ?, rompen la "
            "cadena. " + REINICIAR
        ) from None
    if partes.scheme not in ("postgresql", "postgres"):
        raise ValueError("SUPABASE_DB_URL debe empezar con postgresql://")
    host = partes.hostname or ""
    if not host.endswith("pooler.supabase.com"):
        raise ValueError(
            "SUPABASE_DB_URL debe ser la cadena del Session pooler (…pooler.supabase.com:5432): GitHub no llega "
            "a la conexión directa (IPv6). Si la contraseña tiene símbolos como @ o #, también rompen la "
            "cadena. " + REINICIAR
        )
    if puerto != 5432:
        raise ValueError(
            f"El puerto es {puerto}: usa la cadena del Session pooler (puerto 5432), no la del Transaction pooler (6543)."
        )
    usuario = unquote(partes.username or "")
    if usuario == "postgres":
        raise ValueError(
            "El usuario debe ser postgres.<id del proyecto> (por ejemplo postgres.abcdefghijklmnopqrst), como "
            "viene en la cadena del Session pooler. Con el pooler, «postgres» solo no sirve."
        )
    if not re.fullmatch(r"postgres\.[a-z0-9]{20}", usuario):
        raise ValueError(
            "El usuario de SUPABASE_DB_URL no tiene la forma postgres.<id del proyecto>. Copia de nuevo la cadena "
            "completa del Session pooler y cambia solo la contraseña."
        )
    clave = unquote(partes.password or "")
    if not clave:
        raise ValueError("SUPABASE_DB_URL no trae la contraseña (postgresql://usuario:CONTRASEÑA@servidor…).")
    base = (partes.path or "/postgres").lstrip("/") or "postgres"
    return {"host": host, "puerto": puerto, "usuario": usuario, "clave": clave, "base": base}


def explicar_error(salida: str) -> str:
    """Traduce el error de psql a lo que hay que hacer (psql nunca muestra la contraseña)."""
    texto = salida.lower()
    if "password authentication failed" in texto or "wrong password" in texto:
        return (
            "Supabase rechazó la contraseña (el usuario y el proyecto sí existen). Tiene que ser la contraseña de "
            "la BASE DE DATOS, no la de tu cuenta de Supabase. " + REINICIAR + " Después de cambiarla, espera "
            "unos minutos antes de volver a ejecutar."
        )
    if "tenant or user not found" in texto:
        return (
            "El pooler no encontró el proyecto: el usuario o la región de la cadena no coinciden. Copia de nuevo "
            "la cadena completa del Session pooler (Supabase → Connect) y cambia solo la contraseña."
        )
    if "could not translate host name" in texto or "name or service not known" in texto:
        return "No existe el servidor de la cadena: copia de nuevo la del Session pooler (Supabase → Connect)."
    if "circuit breaker" in texto:
        return "Supabase bloqueó un rato las conexiones por muchos intentos fallidos. Espera 30 minutos y vuelve a ejecutar."
    if "timeout" in texto or "connection refused" in texto or "network is unreachable" in texto:
        return (
            "No hubo conexión con el pooler (red o bloqueo temporal por intentos fallidos). Espera 30 minutos y "
            "vuelve a ejecutar."
        )
    primera = next((linea for linea in salida.splitlines() if linea.strip()), "error desconocido")
    return f"No se pudo conectar con la base: {primera.strip()[:300]}"


def main() -> int:
    try:
        c = revisar_cadena(os.environ.get("SUPABASE_DB_URL", ""))
    except ValueError as e:
        print(f"::error::{e}")
        return 1
    print(f"Cadena: usuario {c['usuario']}, servidor {c['host']}:{c['puerto']}, base {c['base']}.")

    entorno = {k: v for k, v in os.environ.items() if k not in ("SUPABASE_DB_URL", "BACKUP_PASSPHRASE")}
    entorno.update({"PGPASSWORD": c["clave"], "PGSSLMODE": "require", "PGCONNECT_TIMEOUT": "20"})
    r = subprocess.run(
        ["psql", "-h", c["host"], "-p", str(c["puerto"]), "-U", c["usuario"], "-d", c["base"], "-w",
         "-tAc", "SELECT 1"],
        env=entorno, capture_output=True, text=True, check=False,
    )
    if r.returncode != 0:
        print(f"::error::{explicar_error(r.stderr)}")
        return 1
    print("Conexión correcta: el usuario y la contraseña son los de la base de datos.")

    if not re.fullmatch(r"[A-Za-z0-9]+", c["clave"]):
        print(
            "::warning::La contraseña es correcta, pero tiene símbolos. La CLI de Supabase puede fallar con "
            "contraseñas que van codificadas en la cadena (supabase/cli#5175). Si el paso siguiente falla con "
            "«password authentication failed», " + REINICIAR[0].lower() + REINICIAR[1:]
        )
    return 0


if __name__ == "__main__":
    sys.exit(main())
