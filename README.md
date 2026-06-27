# 🧹 Windows Cleanup Tool

Script em **PowerShell** para fazer uma varredura de manutenção no PC com Windows:
limpa caches e arquivos temporários, mapeia os maiores arquivos do disco e permite
excluí-los com confirmação — sempre com **proteções para não apagar arquivos críticos
do sistema**.

> ⚠️ Use por sua conta e risco. Apesar das travas de segurança, sempre teste no modo
> simulação (`-WhatIf`) antes de rodar de verdade.

---

## ✨ Funcionalidades

- **Limpeza segura de caches e temporários** — apenas locais conhecidos:
  - `TEMP` do usuário e do Windows, Prefetch, cache do Windows Update, miniaturas
  - Cache de navegadores: Chrome, Edge, Firefox
  - Crash dumps e caches de desenvolvimento (npm, pip, NuGet)
  - Esvazia a Lixeira
- **Mapeamento dos maiores arquivos** de qualquer pasta (top N, com tamanho mínimo configurável)
- **Exclusão interativa** com confirmação individual para cada arquivo
- **Resumo final** com a lista do que foi limpo/excluído e o **espaço total liberado**
- **Modo simulação** (`-WhatIf`): mostra tudo que seria feito sem apagar nada

## 🛡️ Proteções contra exclusão acidental

- **Pastas protegidas** (nunca tocadas): `Windows`, `Program Files`, `Program Files (x86)`,
  Boot, Recovery, `System Volume Information`, Lixeira, além de `Documentos`, `Desktop`,
  `Imagens` e `Vídeos` do usuário.
- **Extensões críticas** (`.sys`, `.dll`, `.exe`, `.drv`, `.efi`, `.msi`, `.cat`, `.inf`)
  exigem confirmação extra digitando `SIM`.
- Arquivos em pastas protegidas aparecem marcados como `[PROTEGIDO]` e ficam **bloqueados**
  para exclusão.

---

## 📋 Requisitos

- Windows 10 ou 11
- PowerShell 5.1+ (já vem no Windows)
- **Administrador** recomendado (para limpar caches do sistema)

## 🚀 Como usar

### Opção 1 — Dois cliques (mais fácil)

| Arquivo | O que faz |
|---|---|
| `Limpeza-PC (TESTE).bat` | Roda em **modo simulação** (`-WhatIf`). Mostra a interface, **não apaga nada**. Comece por aqui. |
| `Limpeza-PC.bat` | Roda **de verdade** e pede permissão de Administrador automaticamente. |

### Opção 2 — Pelo PowerShell

```powershell
# Modo simulação (recomendado para testar):
powershell -ExecutionPolicy Bypass -File ".\Limpeza-PC.ps1" -WhatIf

# Execução real:
powershell -ExecutionPolicy Bypass -File ".\Limpeza-PC.ps1"
```

### Parâmetros opcionais

```powershell
# Listar os 50 maiores arquivos a partir de 500 MB:
powershell -ExecutionPolicy Bypass -File ".\Limpeza-PC.ps1" -TopN 50 -MinTamanhoMB 500
```

| Parâmetro | Padrão | Descrição |
|---|---|---|
| `-TopN` | `25` | Quantidade de maiores arquivos a listar |
| `-MinTamanhoMB` | `100` | Tamanho mínimo (MB) para um arquivo entrar na lista |
| `-WhatIf` | — | Modo simulação: não apaga nada |

---

## 🧭 Menu

Ao rodar, você verá um menu:

```
1) Limpar caches e temporarios (seguro)
2) Mapear maiores arquivos + opcao de excluir
3) Fazer tudo (1 e 2)
0) Sair
```

## ❓ "ExecutionPolicy" bloqueou o script?

Rode antes (afeta só a sessão atual, não muda config global):

```powershell
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
```

Os arquivos `.bat` já fazem isso automaticamente com `-ExecutionPolicy Bypass`.

---

## 📂 Estrutura do projeto

```
.
├── Limpeza-PC.ps1            # Script principal
├── Limpeza-PC.bat           # Lançador (execução real, pede admin)
├── Limpeza-PC (TESTE).bat   # Lançador (modo simulação -WhatIf)
├── README.md
├── LICENSE
└── .gitignore
```

## 📄 Licença

Distribuído sob a licença MIT. Veja [LICENSE](LICENSE).
