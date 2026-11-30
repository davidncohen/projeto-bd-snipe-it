import subprocess
import sys

import pymysql

TABELAS = ["assets", "models", "categories", "manufacturers", "status_labels", "users", "locations",
           "companies", "departments", "suppliers", "action_logs", "maintenances", "licenses",
           "accessories", "consumables"]

EXTRAS = {
    "assets": ["asset_tag", "serial", "purchase_cost", "assigned_type", "checkout_counter", "deleted_at"],
    "models": ["name", "model_number"],
    "categories": ["name", "category_type"],
    "manufacturers": ["name"],
    "status_labels": ["name", "deployable", "pending", "archived"],
    "users": ["username", "email", "deleted_at"],
    "locations": ["name", "city"],
    "companies": ["name"],
    "departments": ["name"],
    "suppliers": ["name"],
    "action_logs": ["action_type", "item_type", "target_type", "created_at"],
    "maintenances": ["item_type", "asset_maintenance_type", "cost", "completed_at"],
    "licenses": ["name", "seats", "expiration_date"],
    "accessories": ["name", "qty"],
    "consumables": ["name", "qty"],
}

RELACOES = [
    ("assets", "model_id", "models", "N:1"),
    ("assets", "status_id", "status_labels", "N:1"),
    ("assets", "supplier_id", "suppliers", "N:1"),
    ("assets", "company_id", "companies", "N:1"),
    ("assets", "location_id", "locations", "N:1"),
    ("assets", "rtd_location_id", "locations", "N:1"),
    ("assets", "assigned_to", "users", "poli"),
    ("assets", "assigned_to", "locations", "poli"),
    ("models", "manufacturer_id", "manufacturers", "N:1"),
    ("models", "category_id", "categories", "N:1"),
    ("users", "department_id", "departments", "N:1"),
    ("users", "location_id", "locations", "N:1"),
    ("users", "manager_id", "users", "N:1"),
    ("users", "legacy_company_id", "companies", "N:1"),
    ("departments", "company_id", "companies", "N:1"),
    ("departments", "location_id", "locations", "N:1"),
    ("departments", "manager_id", "users", "N:1"),
    ("locations", "parent_id", "locations", "N:1"),
    ("locations", "manager_id", "users", "N:1"),
    ("locations", "company_id", "companies", "N:1"),
    ("maintenances", "item_id", "assets", "poli"),
    ("maintenances", "supplier_id", "suppliers", "N:1"),
    ("licenses", "manufacturer_id", "manufacturers", "N:1"),
    ("licenses", "category_id", "categories", "N:1"),
    ("licenses", "supplier_id", "suppliers", "N:1"),
    ("accessories", "category_id", "categories", "N:1"),
    ("accessories", "manufacturer_id", "manufacturers", "N:1"),
    ("accessories", "location_id", "locations", "N:1"),
    ("consumables", "category_id", "categories", "N:1"),
    ("consumables", "manufacturer_id", "manufacturers", "N:1"),
    ("consumables", "location_id", "locations", "N:1"),
    ("action_logs", "item_id", "assets", "poli"),
    ("action_logs", "item_id", "licenses", "poli"),
    ("action_logs", "item_id", "accessories", "poli"),
    ("action_logs", "item_id", "consumables", "poli"),
    ("action_logs", "target_id", "users", "poli"),
    ("action_logs", "created_by", "users", "N:1"),
]


NUCLEO = ["assets", "models", "categories", "manufacturers", "status_labels", "users", "locations",
          "departments", "maintenances", "suppliers"]


def main():
    saida = sys.argv[1] if len(sys.argv) > 1 else "diagrama_er"
    tabelas = NUCLEO if len(sys.argv) > 2 and sys.argv[2] == "nucleo" else TABELAS
    relacoes = [r for r in RELACOES if r[0] in tabelas and r[2] in tabelas]
    con = pymysql.connect(host="127.0.0.1", user="snipeit", password="snipeit", database="snipeit")
    cur = con.cursor()
    fks = {(o, c) for o, c, _, _ in relacoes}
    linhas = ['digraph ER {', 'graph [rankdir=LR, splines=true, nodesep=0.35, ranksep=1.1, fontname="DejaVu Sans", '
              'bgcolor="white", pad=0.3];',
              'node [shape=plaintext, fontname="DejaVu Sans", fontsize=10];',
              'edge [fontname="DejaVu Sans", fontsize=8, color="#555555", arrowhead=teeodot, arrowtail=crowodot, dir=both];']
    for t in tabelas:
        cur.execute("SELECT COLUMN_NAME, COLUMN_TYPE, COLUMN_KEY FROM information_schema.COLUMNS "
                    "WHERE TABLE_SCHEMA='snipeit' AND TABLE_NAME=%s ORDER BY ORDINAL_POSITION", (t,))
        cols = cur.fetchall()
        mostrar = [c for c in cols if c[2] == "PRI" or (t, c[0]) in fks or c[0] in EXTRAS.get(t, [])]
        cor = "#1f4e79" if t in ("assets", "models", "users", "action_logs") else "#3c6e91"
        html = [f'<TABLE BORDER="0" CELLBORDER="1" CELLSPACING="0" CELLPADDING="3">',
                f'<TR><TD BGCOLOR="{cor}" PORT="pk"><FONT COLOR="white"><B>{t}</B></FONT></TD></TR>']
        for nome, tipo, chave in mostrar:
            tipo = tipo.replace(" unsigned", " unsig.")
            if chave == "PRI":
                rot = f'<B>PK  {nome}</B>  <FONT COLOR="#777777">{tipo}</FONT>'
            elif (t, nome) in fks:
                rot = f'<I>FK* {nome}</I>  <FONT COLOR="#777777">{tipo}</FONT>'
            else:
                rot = f'{nome}  <FONT COLOR="#777777">{tipo}</FONT>'
            html.append(f'<TR><TD ALIGN="LEFT" PORT="{nome}">{rot}</TD></TR>')
        html.append(f'<TR><TD ALIGN="LEFT"><FONT COLOR="#999999" POINT-SIZE="8">{len(cols)} colunas no total</FONT></TD></TR>')
        html.append('</TABLE>')
        linhas.append(f'{t} [label=<{"".join(html)}>];')
    for o, c, d, tipo in relacoes:
        estilo = 'style=dashed, color="#c0392b", label="polimórfico"' if tipo == "poli" else 'style=dashed'
        linhas.append(f'{o}:{c} -> {d}:pk [{estilo}];')
    linhas.append('}')
    with open(saida + ".dot", "w", encoding="utf-8") as f:
        f.write("\n".join(linhas))
    for fmt in ("png", "svg"):
        subprocess.run(["dot", f"-T{fmt}", "-Gdpi=130", saida + ".dot", "-o", f"{saida}.{fmt}"], check=True)


if __name__ == "__main__":
    main()
