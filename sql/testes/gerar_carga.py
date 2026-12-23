# Gera uma carga de teste (~3 anos de consultas, 30/dia) para medir os índices.
# Uso: python3 gerar_carga.py > carga.sql ; mysql -u root < carga.sql
# Correr depois do esquema (sql/schema), do povoamento e de sql/queries/01_vistas.sql,
# e antes de sql/gatilhos/gatilhos.sql e de sql/queries/03_indices.sql. Não é o povoamento oficial.
import random, datetime as dt
random.seed(7)
out=[]
w=out.append
w("USE VetCare;")
# extra codigos postais
locs=['Braga','Guimarães','Barcelos','Vila Verde','Porto','Famalicão','Esposende','Fafe','Amares','Póvoa de Lanhoso']
cps=[]
for i in range(1500):
    cp=f"{4100+i//10:04d}-{100+i%10*7:03d}"; cps.append(cp)
w("INSERT INTO CodigoPostal VALUES "+",".join(f"('{c}','{random.choice(locs)}')" for c in cps)+";")
NC=2000; NA=3000
rows=[]
for i in range(NC):
    rows.append(f"({100+i},'{300000000+i}','Cliente {i}',NULL,'Rua {i}','{random.choice(cps)}')")
w("INSERT INTO Cliente VALUES "+",".join(rows)+";")
rows=[]
for i in range(NA):
    rows.append(f"({100+i},'Animal{i:04d}','Cão',NULL,'{random.choice('MF')}',NULL,NULL,'ativo',{100+random.randrange(NC)})")
w("INSERT INTO Animal VALUES "+",".join(rows)+";")
# consultas 2024-01-01..2026-12-18, 30/day
start=dt.date(2024,1,1); cid=1000; cons=[]; rec=[]
d=start
while d<dt.date(2026,12,19):
    if d.weekday()<6:
        slots=random.sample([(v,h) for v in (1,2,3,4) for h in range(16)],30)
        for v,h in slots:
            hora=f"{9+h//2:02d}:{30*(h%2):02d}"
            st=random.choices(['paga','realizada','cancelada'],[90,3,7])[0]
            a=100+random.randrange(NA)
            if st=='cancelada':
                cons.append(f"({cid},'{d}','{hora}','Check-up','cancelada',NULL,NULL,{a},{v},5,'{d}',30,NULL,NULL,NULL)")
            elif st=='realizada':
                cons.append(f"({cid},'{d}','{hora}','Check-up','realizada',10,'ok',{a},{v},5,'{d}',30,NULL,NULL,NULL)")
            else:
                cons.append(f"({cid},'{d}','{hora}','Check-up','paga',10,'ok',{a},{v},5,'{d}',30,30,'{d}','mbway')")
            if st!='cancelada' and random.random()<0.4:
                for m in random.sample(range(1,9),random.choice([1,1,2])):
                    rec.append(f"({cid},{m},{random.randint(1,30)},'1','24h',7,1.00)")
            cid+=1
    d+=dt.timedelta(days=1)
for i in range(0,len(cons),2000):
    w("INSERT INTO Consulta VALUES "+",".join(cons[i:i+2000])+";")
for i in range(0,len(rec),2000):
    w("INSERT INTO Receita VALUES "+",".join(rec[i:i+2000])+";")
aud=[]
for i in range(60000):
    aud.append(f"('Consulta',{random.randint(1000,cid)},'{random.choice(['pagamento','cancelamento','stock'])}',NULL,'x@localhost','2026-0{random.randint(1,9)}-1{random.randint(0,9)} 10:00:00')")
for i in range(0,len(aud),5000):
    w("INSERT INTO Auditoria (tabela,id_registo,operacao,detalhe,utilizador,data_hora) VALUES "+",".join(aud[i:i+5000])+";")
w("ANALYZE TABLE Consulta, Receita, Animal, Cliente, CodigoPostal, Auditoria;")
print("\n".join(out))
