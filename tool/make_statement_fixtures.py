#!/usr/bin/env python3
"""Makes app/test/fixtures/statements: made-up statements of a made-up bank.

Needs openssl 3 and `pip install pypdf==5.1.0 cryptography==44.0.0`. The keys
are new every time and are not kept, so the files differ from run to run. Then
run tool/check_fixtures.dart: random digits can look like a card, then again.
Example: python3 tool/make_statement_fixtures.py
"""

import io
import subprocess
import tempfile
import zlib
from pathlib import Path

from pypdf import PdfReader, PdfWriter

OUT = Path(__file__).parent.parent / "app/test/fixtures/statements"
CSV = "Date;Amount;Text\n2026-12-01;-23.60;Grocery store\n".encode()


def stream(data, extra=b""):
    return b"<< /Length %d %s >>\nstream\n%s\nendstream" % (len(data), extra, data)


def pdf(pages, attachments=()):
    """Pages are (content or stream object, extra keys), attachments are (name, stream object)."""
    objects = [
        None,
        None,
        b"<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica"
        b" /Encoding /WinAnsiEncoding >>",
        b"<< /Type /Font /Subtype /Type0 /BaseFont /Example /Encoding /Identity-H"
        b" /DescendantFonts [5 0 R] /ToUnicode 7 0 R >>",
        b"<< /Type /Font /Subtype /CIDFontType2 /BaseFont /Example /DW 600"
        b" /CIDSystemInfo << /Registry (Adobe) /Ordering (Identity) /Supplement 0 >>"
        b" /FontDescriptor 6 0 R >>",
        b"<< /Type /FontDescriptor /FontName /Example /Flags 4 /ItalicAngle 0"
        b" /FontBBox [0 -200 600 800] /Ascent 800 /Descent -200 /CapHeight 700"
        b" /StemV 80 >>",
        stream(
            b"/CIDInit /ProcSet findresource begin begincmap /CMapName /X def\n"
            b"1 begincodespacerange <0000> <FFFF> endcodespacerange\n"
            b"1 beginbfrange <0410> <044F> <0410> endbfrange\n"
            b"endcmap end"
        ),
    ]

    def add(body):
        objects.append(body)
        return len(objects)

    kids = []
    for content, extra in pages:
        body = add(
            content
            if content.startswith(b"<<")
            else stream(zlib.compress(content), b"/Filter /FlateDecode")
        )
        kids.append(
            add(
                b"<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] %s"
                b" /Resources << /Font << /F1 3 0 R /F2 4 0 R >> >>"
                b" /Contents %d 0 R >>" % (extra, body)
            )
        )
    names = b""
    for name, body in attachments:
        file = add(body)
        spec = add(
            b"<< /Type /Filespec /F (%s) /UF (%s) /EF << /F %d 0 R >> >>"
            % (name, name, file)
        )
        names += b"(%s) %d 0 R " % (name, spec)

    objects[0] = (
        b"<< /Type /Catalog /Pages 2 0 R /Names << /EmbeddedFiles"
        b" << /Names [%s] >> >> >>" % names
    )
    objects[1] = b"<< /Type /Pages /Kids [%s] /Count %d >>" % (
        b" ".join(b"%d 0 R" % kid for kid in kids),
        len(kids),
    )

    out = b"%PDF-1.7\n%\xe2\xe3\xcf\xd3\n"
    offsets = []
    for number, body in enumerate(objects, 1):
        offsets.append(len(out))
        out += b"%d 0 obj\n%s\nendobj\n" % (number, body)
    table = len(out)
    out += b"xref\n0 %d\n0000000000 65535 f \n" % (len(objects) + 1)
    out += b"".join(b"%010d 00000 n \n" % offset for offset in offsets)
    return out + (
        b"trailer\n<< /Size %d /Root 1 0 R >>\nstartxref\n%d\n%%%%EOF\n"
        % (len(objects) + 1, table)
    )


def file_stream(data):
    return stream(zlib.compress(data, 9), b"/Type /EmbeddedFile /Filter /FlateDecode")


def encrypted(data, password, algorithm):
    writer = PdfWriter(clone_from=PdfReader(io.BytesIO(data)))
    writer.encrypt(password, "owner", algorithm=algorithm)
    out = io.BytesIO()
    writer.write(out)
    return out.getvalue()


def save(name, data):
    (OUT / name).write_bytes(data)


def openssl(*args):
    subprocess.run(["openssl", *args], check=True, capture_output=True)


TABLE = (
    b"BT /F1 10 Tf 1 0 0 1 50 780 Tm (2026-12-01) Tj"
    b" 1 0 0 1 150 780 Tm (Grocery store) Tj"
    b" 1 0 0 1 400 780 Tm (-23.60) Tj"
    b" 1 0 0 1 50 760 Tm (2026-12-02) Tj"
    b" 1 0 0 1 400 760 Tm (1 500.00) Tj ET"
)
# As banks of Poland and of Ukraine write a table.
save(
    "windows1250.csv",
    (
        "Wyciąg z rachunku;Bank Przykładowy\r\n"
        "Okres;01.12.2026 - 31.12.2026\r\n"
        "\r\n"
        "Data operacji;Opis operacji;Kwota;Waluta;Saldo po operacji\r\n"
        "18.12.2026;\"Sklep \"\"Żabka\"\"; Łódź\";-23,60;PLN;1 476,40\r\n"
        "17.12.2026;Zwrot za kurs;1 500,00;PLN;1 500,00\r\n"
    ).encode("windows-1250"),
)
save(
    "windows1251.csv",
    (
        "Дата;Опис;Дебет;Кредит\r\n"
        "17.12.2026 09:15:00;Продукти, їжа;45,00;\r\n"
        "18.12.2026 10:30:00;Повернення;;1'200,50\r\n"
        "Вихідний залишок на 18.12.2026: 3 155,50 грн;;;\r\n"
    ).encode("windows-1251"),
)

# "Остаток" ("balance") in the font with a table of characters.
SECOND = b"BT /F2 10 Tf 1 0 0 1 50 700 Tm <%s> Tj ET" % (
    "Остаток".encode("utf-16-be").hex().encode()
)

plain = pdf([(TABLE, b""), (SECOND, b""), (TABLE, b"/Rotate 90")])
save("plain.pdf", plain)
save("attachments.pdf", pdf([(TABLE, b"")], [(b"lines.csv", file_stream(CSV))]))

inner = pdf([(TABLE, b"")], [(b"lines.csv", file_stream(CSV))])
outer = pdf([(b"", b"")], [(b"statement.pdf", file_stream(inner))])
save("password_aes256.pdf", encrypted(outer, "пароль-1", "AES-256"))
save("password_rc4.pdf", encrypted(plain, "secret-1", "RC4-128"))



def twice(data):
    return stream(
        zlib.compress(zlib.compress(data, 9), 9),
        b"/Filter [/FlateDecode /FlateDecode]",
    )


# 101 MiB in less than 2 KB.
save("bomb.pdf", pdf([(b"", b"")], [(b"a", twice(b"0" * (101 * 1024 * 1024)))]))
# 100 MB of commands that do nothing: seconds of one call of pdfium.
save("slow.pdf", pdf([(twice(b"q Q " * 25_000_000), b"")]))
# More than two million characters in a few KB.
save("long.pdf", pdf([(twice(b"BT /F1 1 Tf %s ET" % (b"(%s) Tj " % (b"a" * 100) * 20_001)), b"")]))
save(
    "many.pdf",
    pdf([(b"", b"")], [(b"%d" % i, file_stream(b"0")) for i in range(101)]),
)

nested = plain
for level in range(6):
    nested = pdf([(b"", b"")], [(b"inner.pdf", file_stream(nested))])
save("nested.pdf", nested)

with tempfile.TemporaryDirectory() as directory:
    tmp = Path(directory)
    content = tmp / "content"
    content.write_bytes(plain)

    keys = {
        "rsa": ["-newkey", "rsa:2048"],
        "ec": ["-newkey", "ec", "-pkeyopt", "ec_paramgen_curve:P-384"],
        "ed": ["-newkey", "ed25519"],
    }
    for name, options in keys.items():
        openssl(
            "req", "-x509", "-nodes", *options, "-days", "3650",
            "-subj", "/O=Example Bank/CN=Example Signer",
            "-keyout", str(tmp / f"{name}.key"), "-out", str(tmp / f"{name}.crt"),
        )  # fmt: skip

    def sign(file, key, *options, detached=False, content=content):
        openssl(
            "cms", "-sign", "-binary", "-in", str(content),
            "-signer", str(tmp / f"{key}.crt"), "-inkey", str(tmp / f"{key}.key"),
            "-outform", "DER", "-out", str(OUT / file),
            *([] if detached else ["-nodetach"]), *options,
        )  # fmt: skip

    sign("rsa.p7s", "rsa", "-md", "sha256")
    # Every length is left open, the way big files are signed.
    sign("rsa_stream.p7s", "rsa", "-md", "sha512", "-stream")
    sign("rsa_no_attributes.p7s", "rsa", "-md", "sha256", "-noattr")
    # Begins with the byte of a set in ASN.1.
    digit = tmp / "digit"
    digit.write_bytes(b"1;2026-12-01;-23.60\n")
    sign("digit.p7s", "rsa", "-md", "sha256", "-noattr", content=digit)
    sign("ec_key_id.p7s", "ec", "-md", "sha384", "-keyid")
    sign("no_certificate.p7s", "rsa", "-md", "sha256", "-nocerts")
    sign("sha1.p7s", "rsa", "-md", "sha1")
    sign("ed25519.p7s", "ed", "-md", "sha512")
    sign("detached.p7s", "rsa", "-md", "sha256", detached=True)
    openssl(
        "cms", "-sign", "-binary", "-nodetach", "-in", str(content), "-md", "sha256",
        "-signer", str(tmp / "rsa.crt"), "-inkey", str(tmp / "rsa.key"),
        "-signer", str(tmp / "ec.crt"), "-inkey", str(tmp / "ec.key"),
        "-outform", "DER", "-out", str(OUT / "two_signers.p7s"),
    )  # fmt: skip

save(
    "signed_attachment.pdf",
    pdf([(TABLE, b"")], [(b"other.p7s", file_stream((OUT / "rsa.p7s").read_bytes()))]),
)
