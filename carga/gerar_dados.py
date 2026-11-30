import argparse
import random
from datetime import date, datetime, timedelta

import pymysql
from faker import Faker

REF = datetime(2026, 11, 30, 12, 0, 0)
SENHA_HASH = "$2y$10$uFjxyUVVK/9zEioi24Jj0u.7awTBKF80kCxBSga0m9n7HgNjJ/JlG"
USER = "App\\Models\\User"
ASSET = "App\\Models\\Asset"
LOCATION = "App\\Models\\Location"
LICENSE = "App\\Models\\License"
ACCESSORY = "App\\Models\\Accessory"
CONSUMABLE = "App\\Models\\Consumable"

TABELAS = [
    "action_logs", "maintenances", "license_seats", "licenses", "accessories",
    "consumables", "assets", "models", "categories", "manufacturers",
    "suppliers", "status_labels", "departments", "locations", "company_user",
    "companies",
]

CATEGORIAS = [
    ("Notebook", "asset", (3500, 12000)),
    ("Desktop", "asset", (2500, 8000)),
    ("Monitor", "asset", (700, 3500)),
    ("Celular", "asset", (1200, 7000)),
    ("Tablet", "asset", (1500, 6000)),
    ("Impressora", "asset", (900, 9000)),
    ("Servidor", "asset", (15000, 60000)),
    ("Switch de rede", "asset", (1200, 18000)),
    ("Mouse e teclado", "accessory", None),
    ("Headset", "accessory", None),
    ("Toner e tinta", "consumable", None),
    ("Cabos e adaptadores", "consumable", None),
    ("Sistema operacional", "license", None),
    ("Pacote de escritório", "license", None),
    ("Design e engenharia", "license", None),
    ("Segurança", "license", None),
]

FABRICANTES = {
    "Dell": ["Notebook", "Desktop", "Monitor", "Servidor"],
    "Lenovo": ["Notebook", "Desktop", "Monitor", "Tablet", "Servidor"],
    "HP": ["Notebook", "Desktop", "Monitor", "Impressora", "Servidor"],
    "Apple": ["Notebook", "Celular", "Tablet"],
    "Samsung": ["Celular", "Tablet", "Monitor"],
    "Motorola": ["Celular"],
    "Epson": ["Impressora"],
    "Brother": ["Impressora"],
    "Cisco": ["Switch de rede"],
    "TP-Link": ["Switch de rede"],
    "Logitech": [],
    "Microsoft": [],
    "Adobe": [],
    "Autodesk": [],
    "Kaspersky": [],
}

STATUS = [
    ("Pendente", 0, 1, 0, "#f39c12"),
    ("Pronto para uso", 1, 0, 0, "#00a65a"),
    ("Em manutenção", 0, 0, 0, "#3c8dbc"),
    ("Extraviado", 0, 0, 0, "#dd4b39"),
    ("Arquivado", 0, 0, 1, "#777777"),
    ("Descartado", 0, 0, 1, "#333333"),
]

DEPARTAMENTOS = ["Tecnologia da Informação", "Recursos Humanos", "Financeiro", "Comercial",
                 "Jurídico", "Marketing", "Operações", "Compras", "Diretoria", "Atendimento",
                 "Logística", "Pesquisa e Desenvolvimento"]

CIDADES = [("Manaus", "AM"), ("Belém", "PA"), ("Boa Vista", "RR"), ("Porto Velho", "RO")]

TIPOS_MANUT = {1: "Maintenance", 2: "Repair", 3: "Upgrade", 4: "PAT Test", 5: "Calibration",
               6: "Software Support", 7: "Hardware Support", 8: "Configuration Change"}


def dt_entre(inicio, fim):
    s = int((fim - inicio).total_seconds())
    return inicio + timedelta(seconds=random.randint(0, max(s, 1)))


def lote(cur, sql, linhas, tam=2000):
    for i in range(0, len(linhas), tam):
        cur.executemany(sql, linhas[i:i + tam])


def ins(cur, tabela, colunas, linhas):
    sql = f"INSERT INTO `{tabela}` ({', '.join('`' + c + '`' for c in colunas)}) VALUES ({', '.join(['%s'] * len(colunas))})"
    lote(cur, sql, linhas)


def main():
    ap = argparse.ArgumentParser(description="Carga de dados fictícios no banco do Snipe-IT")
    ap.add_argument("--host", default="127.0.0.1")
    ap.add_argument("--port", type=int, default=3306)
    ap.add_argument("--user", default="snipeit")
    ap.add_argument("--password", default="snipeit")
    ap.add_argument("--db", default="snipeit")
    ap.add_argument("--seed", type=int, default=2026)
    ap.add_argument("--usuarios", type=int, default=600)
    ap.add_argument("--ativos", type=int, default=4000)
    args = ap.parse_args()

    random.seed(args.seed)
    fk = Faker("pt_BR")
    Faker.seed(args.seed)

    con = pymysql.connect(host=args.host, port=args.port, user=args.user, password=args.password,
                          database=args.db, charset="utf8mb4", autocommit=False)
    cur = con.cursor()
    cur.execute("SET FOREIGN_KEY_CHECKS=0")
    for t in TABELAS:
        cur.execute(f"TRUNCATE TABLE `{t}`")
    cur.execute("DELETE FROM users WHERE id > 1")
    cur.execute("ALTER TABLE users AUTO_INCREMENT = 2")
    inicio_empresa = datetime(2019, 1, 1)

    empresas = ["Amazônia Digital Ltda", "Rio Negro Serviços S.A.", "Encontro das Águas Tecnologia",
                "Floresta Viva Indústria"]
    ins(cur, "companies", ["name", "email", "phone", "created_at", "updated_at", "created_by"],
        [(n, f"contato{i + 1}@example.com", fk.phone_number()[:20], inicio_empresa, inicio_empresa, 1)
         for i, n in enumerate(empresas)])
    n_emp = len(empresas)

    locais = []
    for i, (cidade, uf) in enumerate(CIDADES):
        locais.append((f"Sede {cidade}" if i == 0 else f"Filial {cidade}", None, cidade, uf, "BR",
                       fk.street_address()[:191], fk.postcode()[:10], i % n_emp + 1))
    pais = len(locais)
    for pid in range(1, pais + 1):
        cidade, uf = CIDADES[pid - 1]
        for bloco in ["Bloco A", "Bloco B", "Almoxarifado", "Data center"][: 4 if pid == 1 else 3]:
            locais.append((f"{bloco} - {cidade}", pid, cidade, uf, "BR", None, None, (pid - 1) % n_emp + 1))
    ins(cur, "locations", ["name", "parent_id", "city", "state", "country", "address", "zip", "company_id",
                           "created_at", "updated_at", "created_by", "currency"],
        [l + (inicio_empresa, inicio_empresa, 1, "BRL") for l in locais])
    n_loc = len(locais)
    locais_filhos = list(range(pais + 1, n_loc + 1))
    almox = [i + 1 for i, l in enumerate(locais) if l[0].startswith("Almoxarifado")]

    ins(cur, "departments", ["name", "company_id", "location_id", "created_at", "updated_at", "created_by"],
        [(d, random.randint(1, n_emp), random.choice(locais_filhos), inicio_empresa, inicio_empresa, 1)
         for d in DEPARTAMENTOS])
    n_dep = len(DEPARTAMENTOS)

    ins(cur, "manufacturers", ["name", "url", "support_email", "created_at", "updated_at", "created_by"],
        [(m, f"https://www.{m.lower().replace(' ', '').replace('-', '')}.example", "suporte@example.com",
          inicio_empresa, inicio_empresa, 1) for m in FABRICANTES])
    fab_id = {m: i + 1 for i, m in enumerate(FABRICANTES)}

    fornecedores = []
    for _ in range(18):
        fornecedores.append((fk.unique.company()[:191], fk.name()[:100], fk.company_email()[:150],
                             inicio_empresa, inicio_empresa, 1))
    ins(cur, "suppliers", ["name", "contact", "email", "created_at", "updated_at", "created_by"], fornecedores)
    n_forn = len(fornecedores)

    ins(cur, "categories", ["name", "category_type", "require_acceptance", "created_at", "updated_at", "created_by"],
        [(c, t, 1 if c in ("Notebook", "Celular") else 0, inicio_empresa, inicio_empresa, 1)
         for c, t, _ in CATEGORIAS])
    cat_id = {c: i + 1 for i, (c, _, _) in enumerate(CATEGORIAS)}
    faixa_custo = {c: f for c, _, f in CATEGORIAS if f}

    ins(cur, "status_labels", ["name", "deployable", "pending", "archived", "color", "created_at", "updated_at",
                               "created_by"],
        [s + (inicio_empresa, inicio_empresa, 1) for s in STATUS])
    st = {s[0]: i + 1 for i, s in enumerate(STATUS)}

    modelos = []
    for fab, cats in FABRICANTES.items():
        for c in cats:
            for k in range(random.randint(1, 3)):
                nome = f"{fab} {c} {random.choice(['Pro', 'Plus', 'Lite', 'Max', 'Business', 'Ultra'])} {random.randint(100, 999)}"
                modelos.append((nome, f"{fab[:3].upper()}-{random.randint(1000, 9999)}", fab_id[fab], cat_id[c],
                                random.choice([36, 48, 60]), inicio_empresa, inicio_empresa, 1, c))
    ins(cur, "models", ["name", "model_number", "manufacturer_id", "category_id", "eol", "created_at", "updated_at",
                        "created_by"], [m[:-1] for m in modelos])
    n_mod = len(modelos)

    usuarios = []
    vistos = set()
    tecnicos = []
    for i in range(args.usuarios):
        uid = i + 2
        pn, sn = fk.first_name(), fk.last_name()
        base = (pn[0] + sn).lower()
        base = "".join(ch for ch in base.encode("ascii", "ignore").decode() if ch.isalnum()) or "usuario"
        un = base
        k = 1
        while un in vistos:
            k += 1
            un = f"{base}{k}"
        vistos.add(un)
        dep = random.randint(1, n_dep)
        if dep == 1:
            tecnicos.append(uid)
        criado = dt_entre(inicio_empresa, REF - timedelta(days=20))
        excluido = dt_entre(criado, REF) if random.random() < 0.05 else None
        emp = random.randint(1, n_emp)
        usuarios.append([un, f"{un}@example.com", SENHA_HASH, pn, sn, f"{pn} {sn}", 1, dep,
                         random.choice(locais_filhos), None, emp, fk.job()[:191], f"F{10000 + uid}",
                         criado, criado, excluido, 1, "pt-BR", random.random() < 0.15])
    for u in usuarios:
        if random.random() < 0.85:
            u[9] = random.randint(2, args.usuarios + 1)
    ins(cur, "users", ["username", "email", "password", "first_name", "last_name", "display_name", "activated",
                       "department_id", "location_id", "manager_id", "legacy_company_id", "jobtitle", "employee_num",
                       "created_at", "updated_at", "deleted_at", "created_by", "locale", "remote"],
        [tuple(u) for u in usuarios])
    ins(cur, "company_user", ["company_id", "user_id", "created_at", "updated_at"],
        [(u[10], i + 2, u[13], u[13]) for i, u in enumerate(usuarios)])
    ativos_uid = [i + 2 for i, u in enumerate(usuarios) if u[15] is None]
    user_loc = {i + 2: u[8] for i, u in enumerate(usuarios)}
    gerentes = random.sample(ativos_uid, n_dep)
    for d in range(1, n_dep + 1):
        cur.execute("UPDATE departments SET manager_id=%s WHERE id=%s", (gerentes[d - 1], d))
    if not tecnicos:
        tecnicos = [2]
    for l in range(1, pais + 1):
        cur.execute("UPDATE locations SET manager_id=%s WHERE id=%s", (random.choice(ativos_uid), l))

    pesos_status = [("Pronto para uso", 0.80), ("Pendente", 0.05), ("Em manutenção", 0.05),
                    ("Extraviado", 0.02), ("Arquivado", 0.05), ("Descartado", 0.03)]
    ativos, logs, cont = [], [], {}
    for i in range(args.ativos):
        aid = i + 1
        mi = random.randint(1, n_mod)
        cat = modelos[mi - 1][8]
        lo, hi = faixa_custo[cat]
        compra = dt_entre(inicio_empresa, REF - timedelta(days=5))
        criado = compra + timedelta(days=random.randint(0, 10))
        if criado > REF:
            criado = REF - timedelta(days=1)
        r, acc = random.random(), 0
        status = "Pronto para uso"
        for nome, p in pesos_status:
            acc += p
            if r <= acc:
                status = nome
                break
        rtd = random.choice(almox)
        local = rtd
        alvo, tipo_alvo = None, None
        historico = []
        t = criado
        n_ciclos = random.choice([0, 1, 1, 2, 2, 3, 3, 4, 5, 6, 8])
        tecnico = random.choice(tecnicos)
        logs.append((tecnico, "create", None, None, rtd, None, ASSET, aid, criado, criado, criado))
        for c in range(n_ciclos):
            t = t + timedelta(days=random.randint(1, 120))
            if t >= REF:
                break
            u = random.choice(ativos_uid)
            historico.append(("checkout", u, t))
            t2 = t + timedelta(days=random.randint(15, 500))
            ultimo = c == n_ciclos - 1
            if t2 >= REF or (ultimo and status == "Pronto para uso" and random.random() < 0.85):
                alvo, tipo_alvo = u, USER
                break
            historico.append(("checkin from", u, t2))
            t = t2
        if status != "Pronto para uso" and alvo is not None:
            historico.append(("checkin from", alvo, min(t + timedelta(days=30), REF - timedelta(hours=1))))
            alvo, tipo_alvo = None, None
        if status == "Pronto para uso" and alvo is None and random.random() < 0.05:
            loc_alvo = random.choice(locais_filhos)
            tco = dt_entre(criado, REF)
            logs.append((tecnico, "checkout", loc_alvo, LOCATION, loc_alvo, None, ASSET, aid, tco, tco, tco))
            alvo, tipo_alvo, local = loc_alvo, LOCATION, loc_alvo
            cont[aid] = [1, 0]
        n_out = sum(1 for h in historico if h[0] == "checkout")
        n_in = sum(1 for h in historico if h[0] == "checkin from")
        oc = cont.get(aid, [0, 0])
        cont[aid] = [oc[0] + n_out, oc[1] + n_in]
        last_out = max([h[2] for h in historico if h[0] == "checkout"], default=None)
        last_in = max([h[2] for h in historico if h[0] == "checkin from"], default=None)
        for acao, u, quando in historico:
            logs.append((random.choice(tecnicos), acao, u, USER, user_loc[u], None, ASSET, aid, quando, quando, quando))
        if tipo_alvo == USER:
            local = user_loc[alvo]
        auditoria = None
        if random.random() < 0.6:
            auditoria = dt_entre(max(criado, REF - timedelta(days=400)), REF)
            logs.append((random.choice(tecnicos), "audit", None, None, local, "Auditoria periódica", ASSET, aid,
                         auditoria, auditoria, auditoria))
        prox = (auditoria + timedelta(days=365)).date() if auditoria else None
        nome = None
        if random.random() < 0.02:
            nome = random.choice(["Notebook do João 💻", "Celular reserva 📱", "Impressora da recepção 🖨️",
                                  "Servidor ❄️ sala fria"])
        excl = dt_entre(criado, REF) if status == "Descartado" and random.random() < 0.5 else None
        ativos.append((nome, f"PAT-{aid:06d}", mi, fk.bothify("??########").upper(), compra.date(),
                       round(random.uniform(lo, hi), 2), f"PO-{compra.year}-{random.randint(1, 999):03d}",
                       alvo, tipo_alvo, 1, criado, max(criado, last_out or criado, last_in or criado), excl,
                       st[status], random.choice([12, 24, 36]), random.randint(1, n_forn), rtd, local,
                       random.randint(1, n_emp), last_out, last_in, auditoria, prox, cont[aid][0], cont[aid][1], 1,
                       1 if status in ("Arquivado", "Descartado") else 0))
    ins(cur, "assets", ["name", "asset_tag", "model_id", "serial", "purchase_date", "purchase_cost", "order_number",
                        "assigned_to", "assigned_type", "created_by", "created_at", "updated_at", "deleted_at",
                        "status_id", "warranty_months", "supplier_id", "rtd_location_id", "location_id",
                        "company_id", "last_checkout", "last_checkin", "last_audit_date", "next_audit_date",
                        "checkout_counter", "checkin_counter", "physical", "archived"], ativos)

    manut = []
    for _ in range(int(args.ativos * 0.18)):
        aid = random.randint(1, args.ativos)
        a = ativos[aid - 1]
        tipo = random.choice(list(TIPOS_MANUT))
        ini = dt_entre(datetime.combine(a[4], datetime.min.time()), REF)
        dias = random.randint(1, 45)
        fim = ini + timedelta(days=dias)
        concluida = fim < REF and random.random() < 0.92
        garantia = 1 if (ini.date() - a[4]).days < a[14] * 30 else 0
        custo = 0 if garantia and random.random() < 0.7 else round(random.uniform(80, a[5] * 0.35), 2)
        manut.append((aid, ASSET, a[15], TIPOS_MANUT[tipo], tipo,
                      random.choice(["Troca de tela", "Troca de bateria", "Formatação", "Upgrade de memória",
                                     "Limpeza preventiva", "Troca de teclado", "Reparo de placa", "Troca de SSD"]),
                      garantia, ini, fim, dias if concluida else None, custo, fim if concluida else None,
                      random.choice(tecnicos) if concluida else None, ini, ini, 1))
    ins(cur, "maintenances", ["item_id", "item_type", "supplier_id", "asset_maintenance_type", "maintenance_type_id",
                              "name", "is_warranty", "start_date", "expected_completion_date",
                              "asset_maintenance_time", "cost", "completed_at", "completed_by", "created_at",
                              "updated_at", "created_by"], manut)

    licencas = [("Windows 11 Pro", "Microsoft", "Sistema operacional"),
                ("Microsoft 365 Business", "Microsoft", "Pacote de escritório"),
                ("Adobe Creative Cloud", "Adobe", "Design e engenharia"),
                ("Adobe Acrobat Pro", "Adobe", "Pacote de escritório"),
                ("AutoCAD", "Autodesk", "Design e engenharia"),
                ("Kaspersky Endpoint Security", "Kaspersky", "Segurança"),
                ("Windows Server 2022", "Microsoft", "Sistema operacional"),
                ("Visio Plano 2", "Microsoft", "Pacote de escritório"),
                ("Revit", "Autodesk", "Design e engenharia"),
                ("Project Plano 3", "Microsoft", "Pacote de escritório")]
    lic_rows, seats = [], []
    for j in range(30):
        nome, fab, cat = licencas[j % len(licencas)]
        n_seats = random.choice([5, 10, 20, 25, 50, 100])
        compra = dt_entre(datetime(2022, 1, 1), REF - timedelta(days=30)).date()
        venc = compra + timedelta(days=random.choice([365, 730, 1095]))
        lic_rows.append((f"{nome} - lote {j // len(licencas) + 1}", fk.bothify("?????-?????-?????").upper(), compra,
                         round(n_seats * random.uniform(150, 1800), 2), n_seats, random.randint(1, n_forn), venc,
                         random.randint(1, n_emp), fab_id[fab], cat_id[cat], 1, compra, compra))
        for _ in range(n_seats):
            u = random.choice(ativos_uid) if random.random() < 0.7 else None
            seats.append((j + 1, u, 1, compra, compra))
    ins(cur, "licenses", ["name", "serial", "purchase_date", "purchase_cost", "seats", "supplier_id",
                          "expiration_date", "company_id", "manufacturer_id", "category_id", "created_by",
                          "created_at", "updated_at"], lic_rows)
    ins(cur, "license_seats", ["license_id", "assigned_to", "created_by", "created_at", "updated_at"], seats)

    acess = [("Mouse sem fio", "Logitech", "Mouse e teclado"), ("Teclado ABNT2", "Logitech", "Mouse e teclado"),
             ("Kit mouse e teclado", "Microsoft", "Mouse e teclado"), ("Headset USB", "Logitech", "Headset"),
             ("Headset Bluetooth", "Samsung", "Headset")]
    acc_rows = []
    for j in range(25):
        nome, fab, cat = acess[j % len(acess)]
        qty = random.randint(5, 120)
        acc_rows.append((f"{nome} #{j + 1}", cat_id[cat], qty, random.choice(almox), round(random.uniform(40, 600), 2),
                         random.randint(1, n_emp), random.randint(2, 15), fab_id[fab], random.randint(1, n_forn), 1,
                         inicio_empresa, inicio_empresa))
    ins(cur, "accessories", ["name", "category_id", "qty", "location_id", "default_purchase_cost", "company_id",
                             "min_amt", "manufacturer_id", "default_supplier_id", "created_by", "created_at",
                             "updated_at"], acc_rows)

    cons = [("Toner preto", "HP", "Toner e tinta"), ("Cartucho colorido", "Epson", "Toner e tinta"),
            ("Cabo HDMI 2m", "Logitech", "Cabos e adaptadores"), ("Adaptador USB-C", "Apple", "Cabos e adaptadores"),
            ("Cabo de rede Cat6", "TP-Link", "Cabos e adaptadores")]
    cons_rows = []
    for j in range(25):
        nome, fab, cat = cons[j % len(cons)]
        cons_rows.append((f"{nome} #{j + 1}", cat_id[cat], random.choice(almox), random.randint(0, 200),
                          round(random.uniform(15, 450), 2), random.randint(1, n_emp), random.randint(5, 30),
                          fab_id[fab], random.randint(1, n_forn), fk.bothify("ITEM-#####"), 1, inicio_empresa,
                          inicio_empresa))
    ins(cur, "consumables", ["name", "category_id", "location_id", "qty", "default_purchase_cost", "company_id",
                             "min_amt", "manufacturer_id", "default_supplier_id", "item_no", "created_by",
                             "created_at", "updated_at"], cons_rows)

    for _ in range(3000):
        tipo, n = random.choice([(LICENSE, 30), (ACCESSORY, 25), (CONSUMABLE, 25)])
        quando = dt_entre(datetime(2022, 1, 1), REF)
        u = random.choice(ativos_uid)
        logs.append((random.choice(tecnicos), "checkout", u, USER, user_loc[u], None, tipo, random.randint(1, n),
                     quando, quando, quando))

    logs.sort(key=lambda x: x[8])
    ins(cur, "action_logs", ["created_by", "action_type", "target_id", "target_type", "location_id", "note",
                             "item_type", "item_id", "action_date", "created_at", "updated_at"], logs)
    con.commit()

    for t in ["companies", "locations", "departments", "manufacturers", "suppliers", "categories", "status_labels",
              "models", "users", "assets", "maintenances", "licenses", "accessories", "consumables", "action_logs"]:
        cur.execute(f"SELECT COUNT(*) FROM `{t}`")
        print(f"{t:15s} {cur.fetchone()[0]:>7}")
    con.close()


if __name__ == "__main__":
    main()
