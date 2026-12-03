# Instalação no TrueNAS SCALE 25.04 (rede local)

Este guia coloca o sistema para rodar no seu TrueNAS, acessível pelos computadores e celulares
da rede da empresa em `http://IP_DO_TRUENAS:3000`. Ele usa os **Apps** do TrueNAS (que, a partir
da versão 24.10, rodam em Docker) com três containers:

| Container | O que faz |
|-----------|-----------|
| `db`      | Banco de dados PostgreSQL 16 |
| `app`     | O sistema de manutenção (construído a partir deste repositório) |
| `cron`    | Dispara todo dia às 08:00 a verificação de preventivas e os avisos por e-mail |

Os dados ficam em datasets do seu pool, então entram nos snapshots e backups do TrueNAS.

Em todo o guia, troque **`POOL`** pelo nome do seu pool (por exemplo `tank`) e
**`IP_DO_TRUENAS`** pelo IP do TrueNAS (por exemplo `192.168.1.50`).

---

## 1. Deixar o IP do TrueNAS fixo

O endereço do sistema depende do IP do TrueNAS. Se ele mudar, o login para de funcionar.
Confira em **Network → Interfaces** se o IP é estático, ou reserve esse IP para o TrueNAS
no DHCP do seu roteador.

## 2. Criar os datasets

Em **Datasets**, selecione o seu pool e crie (botão **Add Dataset**):

1. `apps` (se ainda não existir)
2. dentro de `apps`: `manutencao`
3. dentro de `manutencao`: `postgres`, `uploads` e `codigo`

Use o **Dataset Preset: Generic** em todos. O resultado deve ser:

```
/mnt/POOL/apps/manutencao/postgres   ← banco de dados
/mnt/POOL/apps/manutencao/uploads    ← fotos e documentos anexados às OS
/mnt/POOL/apps/manutencao/codigo     ← código do sistema (usado só para construir a imagem)
```

## 3. Baixar o código e construir a imagem

Abra **System → Shell** no TrueNAS e rode os comandos abaixo, um de cada vez.

**3.1 Baixar o código do GitHub** (usa um container com git, porque o TrueNAS não traz o git instalado):

```sh
sudo docker run --rm -it -v /mnt/POOL/apps/manutencao/codigo:/git alpine/git clone https://github.com/phcouto72/app_manutencao.git .
```

> Se o repositório for **privado**, o git vai pedir usuário e senha. No campo de senha, use um
> **token** do GitHub, não a sua senha: em github.com → Settings → Developer settings →
> Personal access tokens → Fine-grained tokens, crie um token com acesso de leitura
> (*Contents: Read-only*) só a este repositório.

**3.2 Construir a imagem do sistema** (leva de 3 a 10 minutos):

```sh
sudo docker build -t app-manutencao:latest /mnt/POOL/apps/manutencao/codigo
```

No final deve aparecer algo como `naming to docker.io/library/app-manutencao:latest`.

**3.3 Gerar os segredos.** Rode este comando 3 vezes e anote os 3 resultados:

```sh
openssl rand -hex 24
```

- 1º resultado → **SENHA_DO_BANCO**
- 2º resultado → **SEGREDO_NEXTAUTH**
- 3º resultado → **SEGREDO_CRON**

> Use só valores assim, com letras e números. Símbolos como `$`, `@`, `/`, `+` ou `#`
> quebram o endereço do banco ou o YAML.

## 4. Instalar o app pelo YAML

1. Abra o arquivo [`truenas/docker-compose.yml`](truenas/docker-compose.yml) deste repositório
   em um editor de texto (no computador mesmo).
2. Substitua os valores em MAIÚSCULAS:
   - `POOL` (3 vezes, nos caminhos `/mnt/POOL/...`)
   - `IP_DO_TRUENAS` (1 vez)
   - `SENHA_DO_BANCO` (2 vezes: no `db` e dentro do `DATABASE_URL` do `app`)
   - `SEGREDO_NEXTAUTH` (1 vez)
   - `SEGREDO_CRON` (2 vezes: no `app` e no `cron`)
3. No TrueNAS, vá em **Apps → Discover Apps**, clique no menu **⋮** (canto superior direito)
   e escolha **Install via YAML**.
4. Em **Name**, coloque `manutencao`. Cole o conteúdo do arquivo editado e clique em **Save**.

O TrueNAS sobe os três containers. Em **Apps → Installed**, o app `manutencao` deve ficar
**Running** em um ou dois minutos. Na primeira vez, o `app` cria sozinho as tabelas no banco.

> **Porta 3000 ocupada?** Se outro app já usa a porta 3000, troque a linha `- "3000:3000"` por
> `- "3010:3000"` (por exemplo) e use `:3010` também no `NEXTAUTH_URL`.

## 5. Criar o administrador inicial

No **Shell** do TrueNAS, rode (troque o e-mail e escolha uma senha):

```sh
sudo docker exec -it -e SEED_ADMIN_EMAIL="voce@empresa.com.br" -e SEED_ADMIN_SENHA="UmaSenhaForte123" ix-manutencao-app-1 npm run prisma:seed
```

Se aparecer *No such container*, rode `sudo docker ps` para ver os nomes e use o que tiver
`manutencao` e `app` no nome.

## 6. Acessar

Em qualquer computador ou celular da rede, abra:

```
http://IP_DO_TRUENAS:3000
```

Entre com o e-mail e a senha do passo 5 e troque a senha em **Perfil**.

---

## Avisos por e-mail (opcional)

Sem SMTP o sistema funciona normalmente, só não envia os avisos de preventiva. Para ativar,
edite o app (**Apps → manutencao → Edit**) e preencha no container `app`:

```yaml
SMTP_HOST: "smtp.gmail.com"
SMTP_PORT: "587"
SMTP_USER: "seu.email@gmail.com"
SMTP_PASS: "senha de app do Google (16 letras)"
SMTP_FROM: "Manutencao <seu.email@gmail.com>"
```

Com Gmail é preciso ativar a verificação em duas etapas e gerar uma **senha de app** em
myaccount.google.com → Segurança → Senhas de app. Funciona também com o SMTP do seu domínio,
se você tiver e-mail próprio.

Os avisos são enviados todo dia às 08:00 para os usuários ADMIN e GESTOR ativos. Para testar
na hora, sem esperar o horário:

```sh
curl "http://localhost:3000/api/cron/verificar-agendamentos?secret=SEGREDO_CRON"
```

Para mudar o horário, troque `0 8 * * *` no container `cron` (minuto, hora, ...).

## Atualizar o sistema (depois de um `git push` com mudanças)

No **Shell** do TrueNAS:

```sh
sudo sh /mnt/POOL/apps/manutencao/codigo/truenas/atualizar.sh
```

O script baixa o código novo e reconstrói a imagem. Depois, em **Apps**, selecione o app
`manutencao` e clique em **Stop** e depois em **Start**.

## Backup

- **Snapshots:** em **Data Protection → Periodic Snapshot Tasks**, crie uma tarefa diária para
  o dataset `POOL/apps/manutencao` (marcando *Recursive*). Isso cobre banco e anexos.
- **Cópia do banco em arquivo** (mais segura para restaurar em outra máquina):

  ```sh
  sudo sh -c 'docker exec ix-manutencao-db-1 pg_dump -U manutencao manutencao > /mnt/POOL/apps/manutencao/backup-$(date +%F).sql'
  ```

  Dá para agendar esse comando em **System → Advanced → Cron Jobs** (usuário `root`).

## HTTPS na rede interna (opcional)

Para abrir o TrueNAS e o sistema com cadeado e sem aviso do navegador, usando um certificado
gratuito do Let's Encrypt e um domínio cujo DNS esteja no Cloudflare:

1. **DNS no Cloudflare:** crie registros `A` (modo *DNS only*) apontando para o IP do TrueNAS,
   por exemplo `truenas.seudominio.com.br` e `manutencao.seudominio.com.br`.
2. **Token do Cloudflare:** em *My Profile → API Tokens → Create Token*, use o modelo
   *Edit zone DNS*, limitado à zona do domínio, e acrescente a permissão *Zone: Read*.
3. **TrueNAS:** em *Credentials → Certificates*:
   - em *ACME DNS-Authenticators*, adicione um do tipo `cloudflare` e cole o token só no campo *API Token*;
   - crie um CSR com os dois nomes, como *Common Name* e *Subject Alternative Names*;
   - crie o certificado ACME a partir do CSR, no diretório de produção do Let's Encrypt.
   O TrueNAS renova esse certificado sozinho.
4. **Tela do TrueNAS:** em *System → General Settings → GUI*, escolha o novo certificado.
5. **Sistema de Manutenção:** copie [`truenas/nginx-https.conf`](truenas/nginx-https.conf)
   para `/mnt/POOL/apps/manutencao/nginx.conf` e ajuste os nomes. No YAML do app:
   - mude o `NEXTAUTH_URL` para `https://manutencao.seudominio.com.br:8443`;
   - remova o bloco `ports` do `app`;
   - acrescente o serviço abaixo:

   ```yaml
     proxy:
       image: nginx:1.27-alpine
       restart: unless-stopped
       depends_on:
         - app
       ports:
         - "8443:8443"
         - "3000:3000"
       volumes:
         - /mnt/POOL/apps/manutencao/nginx.conf:/etc/nginx/conf.d/default.conf:ro
         - /etc/certificates:/certs:ro
       command:
         - sh
         - -c
         - nginx -g 'daemon off;' & while sleep 21600; do nginx -s reload; done
   ```

   O nginx relê o certificado a cada 6 horas, então as renovações entram sozinhas. O
   endereço antigo `http://IP:3000` passa a redirecionar para o HTTPS.
6. **Roteador:** se os nomes não resolverem dentro da rede, o DNS do roteador está barrando
   nomes públicos que apontam para IPs internos (proteção contra *DNS rebinding*). No
   OPNsense, cadastre os dois nomes em *Services → Unbound DNS → Overrides*.

## Problemas comuns

| Sintoma | O que fazer |
|---------|-------------|
| O app não sobe e o log do `db` fala em *permission denied* | Em **Datasets**, edite as permissões de `postgres` e deixe o dono como `root`, sem ACL extra; ou recrie o dataset com o preset **Generic**. |
| Erro `pull access denied for app-manutencao` | A imagem não foi construída: refaça o passo 3.2. |
| A tela de login volta para ela mesma depois de entrar | O `NEXTAUTH_URL` não bate com o endereço digitado no navegador (IP ou porta diferentes). |
| Anexos somem depois de atualizar | Confira se a linha `/mnt/POOL/apps/manutencao/uploads:/app/uploads` está com o pool certo. |

Para ver os logs: **Apps → manutencao → Workloads**, ícone de logs de cada container.
