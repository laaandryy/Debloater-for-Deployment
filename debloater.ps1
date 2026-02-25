<#
.SYNOPSIS
    Script de nettoyage Windows 11 23H2/24H2 pour déploiement MDT/SCCM.
    Supprime les bloatwares sans casser le Store ou les apps système critiques.

.DESCRIPTION
    - Désactive "Microsoft Consumer Experience" (pubs dans le menu démarrer)
    - Désactive Windows Copilot (système + utilisateur)
    - Désactive Cortana
    - Supprime les applications Appx spécifiées (Provisioned + Installed pour TOUS les utilisateurs)
    - Logs d'execution détaillés dans C:\Windows\Temp\

.NOTES
    Version: 2.0
    Auteur: Claude AI
    Contexte: SYSTEM ou Administrateur
#>

# --- CONFIGURATION ---
$LogTag = "[DEBLOAT]"
$LogFile = "C:\Windows\Temp\Debloat_$(Get-Date -Format 'yyyyMMdd_HHmmss').log"

# Liste des applications À SUPPRIMER
$BloatwareList = @(
    # --- Publicité / Services Tiers ---
    "Microsoft.Clipchamp.Clipchamp"
    "Clipchamp.Clipchamp"
    "Microsoft.BingNews"
    "Microsoft.BingWeather"
    "Microsoft.BingFinance"
    "Microsoft.BingSearch"
    "Microsoft.MicrosoftSolitaireCollection"
    "Microsoft.Getstarted"              # Conseils / Astuces
    "Microsoft.GetHelp"
    "Microsoft.WindowsFeedbackHub"
    "Microsoft.People"
    "Microsoft.Todos"
    "Microsoft.PowerAutomateDesktop"
    
    # --- Applications Média Legacy ---
    "Microsoft.ZuneMusic"               # Groove Music
    "Microsoft.ZuneVideo"               # Films et TV
    "Microsoft.WindowsMaps"
    "Microsoft.WindowsSoundRecorder"   # Magnétophone
    
    # --- Office / M365 Stub ---
    "Microsoft.MicrosoftOfficeHub"      # App "Office" préinstallée
    "Microsoft.OutlookForWindows"       # Nouvel Outlook (Appx)
    "Microsoft.OneNote"                 # OneNote UWP
    
    # --- Communication / Social ---
    "Microsoft.YourPhone"               # Lien avec votre téléphone
    "Microsoft.549981C3F5F10"           # Cortana (app standalone)
    "MicrosoftCorporationII.QuickAssist" # Assistance rapide
    
    # --- Windows 11 23H2/24H2 Spécifique ---
    "Microsoft.Windows.DevHome"         # Dev Home (outils développeurs)
    "MicrosoftWindows.Client.WebExperience" # Widgets Board
    "Microsoft.MixedReality.Portal"     # Portail Réalité Mixte
    
    # --- Jeux et Apps Tierces (si présents dans l'image OEM) ---
    "SpotifyAB.SpotifyMusic"
    "Spotify"
    "Netflix"
    "Disney"
    "TikTok"
    "Instagram"
    "Facebook"
    "LinkedInforWindows"
    "CandyCrush"
    "Microsoft.MinecraftEducationEdition"
    
    # --- Xbox ---
    # ATTENTION : Xbox Game Bar permet la capture d'écran (Win+G)
    "Microsoft.GamingApp"
    "Microsoft.XboxApp"
    "Microsoft.Xbox.TCUI"
    "Microsoft.XboxGameOverlay"
    "Microsoft.XboxGamingOverlay"
    "Microsoft.XboxIdentityProvider"
    "Microsoft.XboxSpeechToTextOverlay"
)

# --- FONCTIONS ---

Function Write-Log {
    Param ([string]$Message, [string]$Level = "INFO")
    $Timestamp = Get-Date -Format 'yyyy-MM-dd HH:mm:ss'
    $Entry = "$Timestamp [$Level] $LogTag $Message"
    
    # Affichage console avec couleur selon niveau
    Switch ($Level) {
        "ERROR"   { Write-Host $Entry -ForegroundColor Red }
        "WARNING" { Write-Host $Entry -ForegroundColor Yellow }
        "SUCCESS" { Write-Host $Entry -ForegroundColor Green }
        Default   { Write-Host $Entry }
    }
    
    # Écriture dans le fichier log
    Add-Content -Path $LogFile -Value $Entry -ErrorAction SilentlyContinue
}

Function Test-AdminPrivileges {
    $CurrentUser = [Security.Principal.WindowsIdentity]::GetCurrent()
    $Principal = New-Object Security.Principal.WindowsPrincipal($CurrentUser)
    Return $Principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

# --- VÉRIFICATIONS PRÉALABLES ---
Write-Log "=== DÉBUT DU SCRIPT DE DEBLOAT WINDOWS 11 ===" "INFO"
Write-Log "Fichier de log : $LogFile" "INFO"

If (-NOT (Test-AdminPrivileges)) {
    Write-Log "ERREUR CRITIQUE : Ce script nécessite des privilèges administrateur." "ERROR"
    Exit 1
}

Write-Log "Privilèges administrateur confirmés." "SUCCESS"
Write-Log "Système d'exploitation : $((Get-CimInstance Win32_OperatingSystem).Caption)" "INFO"

# --- ÉTAPE 1 : CONFIGURATION REGISTRE & POLICIES ---
Write-Log "=== ÉTAPE 1 : APPLICATION DES RESTRICTIONS REGISTRE ===" "INFO"

Try {
    # 1. Bloquer l'installation silencieuse des apps grand public (Candy Crush, etc.)
    $CloudContentPath = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent"
    If (!(Test-Path $CloudContentPath)) { 
        New-Item $CloudContentPath -Force | Out-Null 
        Write-Log "Clé créée : $CloudContentPath" "INFO"
    }
    New-ItemProperty -Path $CloudContentPath -Name "DisableWindowsConsumerFeatures" -Value 1 -PropertyType DWORD -Force -ErrorAction Stop | Out-Null
    Write-Log "Microsoft Consumer Experience désactivé" "SUCCESS"

    # 2. Désactiver Windows Copilot (Système)
    $CopilotPath = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsCopilot"
    If (!(Test-Path $CopilotPath)) { 
        New-Item $CopilotPath -Force | Out-Null 
    }
    New-ItemProperty -Path $CopilotPath -Name "TurnOffWindowsCopilot" -Value 1 -PropertyType DWORD -Force -ErrorAction Stop | Out-Null
    Write-Log "Windows Copilot désactivé (HKLM)" "SUCCESS"

    # 3. Désactiver Copilot pour l'utilisateur courant (Important pour MDT)
    $CopilotUserPath = "HKCU:\Software\Policies\Microsoft\Windows\WindowsCopilot"
    If (!(Test-Path $CopilotUserPath)) { 
        New-Item $CopilotUserPath -Force | Out-Null 
    }
    New-ItemProperty -Path $CopilotUserPath -Name "TurnOffWindowsCopilot" -Value 1 -PropertyType DWORD -Force -ErrorAction Stop | Out-Null
    Write-Log "Windows Copilot désactivé (HKCU)" "SUCCESS"

    # 4. Désactiver Cortana
    $CortanaPath = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search"
    If (!(Test-Path $CortanaPath)) { 
        New-Item $CortanaPath -Force | Out-Null 
    }
    New-ItemProperty -Path $CortanaPath -Name "AllowCortana" -Value 0 -PropertyType DWORD -Force -ErrorAction Stop | Out-Null
    Write-Log "Cortana désactivé" "SUCCESS"

    # 5. Désactiver les suggestions de contenu dans Paramètres
    New-ItemProperty -Path $CloudContentPath -Name "DisableSoftLanding" -Value 1 -PropertyType DWORD -Force -ErrorAction Stop | Out-Null
    New-ItemProperty -Path $CloudContentPath -Name "DisableWindowsSpotlightFeatures" -Value 1 -PropertyType DWORD -Force -ErrorAction Stop | Out-Null
    Write-Log "Suggestions de contenu Windows désactivées" "SUCCESS"

    # 6. Désactiver les Widgets (Optionnel - Décommentez si nécessaire)
    # $DshPath = "HKLM:\SOFTWARE\Policies\Microsoft\Dsh"
    # If (!(Test-Path $DshPath)) { New-Item $DshPath -Force | Out-Null }
    # New-ItemProperty -Path $DshPath -Name "AllowNewsAndInterests" -Value 0 -PropertyType DWORD -Force | Out-Null
    # Write-Log "Widgets (News & Interests) désactivés" "SUCCESS"

    # 7. Désactiver OneDrive
    $OneDrivePath = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\OneDrive"
    If (!(Test-Path $OneDrivePath)) { New-Item $OneDrivePath -Force | Out-Null }
    New-ItemProperty -Path $OneDrivePath -Name "DisableFileSyncNGSC" -Value 1 -PropertyType DWORD -Force | Out-Null
    Write-Log "OneDrive désactivé" "SUCCESS"

} Catch {
    Write-Log "ERREUR lors de la configuration du registre : $_" "ERROR"
}

# --- ÉTAPE 2 : SUPPRESSION DES PAQUETS PROVISIONNÉS ---
Write-Log "=== ÉTAPE 2 : SUPPRESSION DES PAQUETS PROVISIONNÉS ===" "INFO"

Try {
    $Provisioned = Get-AppxProvisionedPackage -Online -ErrorAction Stop
    Write-Log "Nombre de paquets provisionnés trouvés : $($Provisioned.Count)" "INFO"
    
    $RemovedProvisionedCount = 0
    
    ForEach ($App in $BloatwareList) {
        $Packages = $Provisioned | Where-Object { $_.DisplayName -like "*$App*" }
        
        ForEach ($Package in $Packages) {
            Write-Log "Tentative de suppression du paquet provisionné : $($Package.DisplayName)" "INFO"
            Try {
                Remove-AppxProvisionedPackage -Online -PackageName $Package.PackageName -ErrorAction Stop | Out-Null
                Write-Log "Supprimé : $($Package.DisplayName)" "SUCCESS"
                $RemovedProvisionedCount++
            }
            Catch {
                Write-Log "ERREUR : Impossible de supprimer $($Package.DisplayName) - $_" "ERROR"
            }
        }
    }
    
    Write-Log "Total paquets provisionnés supprimés : $RemovedProvisionedCount" "SUCCESS"
    
} Catch {
    Write-Log "ERREUR CRITIQUE lors de l'analyse des paquets provisionnés : $_" "ERROR"
}

# --- ÉTAPE 3 : SUPPRESSION DES PAQUETS INSTALLÉS (TOUS LES UTILISATEURS) ---
Write-Log "=== ÉTAPE 3 : SUPPRESSION DES PAQUETS INSTALLÉS ===" "INFO"

Try {
    $RemovedInstalledCount = 0
    
    ForEach ($App in $BloatwareList) {
        # CORRECTION MAJEURE : Ajout de -AllUsers pour nettoyer tous les profils
        $Packages = Get-AppxPackage -Name "*$App*" -AllUsers -ErrorAction SilentlyContinue
        
        ForEach ($Package in $Packages) {
            Write-Log "Désinstallation de : $($Package.Name) (Version: $($Package.Version))" "INFO"
            Try {
                Remove-AppxPackage -Package $Package.PackageFullName -AllUsers -ErrorAction Stop
                Write-Log "Désinstallé : $($Package.Name)" "SUCCESS"
                $RemovedInstalledCount++
            }
            Catch {
                # Certaines apps peuvent être verrouillées par le système
                Write-Log "Avertissement : Échec de la désinstallation de $($Package.Name) - $_" "WARNING"
            }
        }
    }
    
    Write-Log "Total paquets installés supprimés : $RemovedInstalledCount" "SUCCESS"
    
} Catch {
    Write-Log "ERREUR lors de la suppression des paquets installés : $_" "ERROR"
}

# --- ÉTAPE 4 : NETTOYAGE OPTIONNEL SUPPLÉMENTAIRE ---
Write-Log "=== ÉTAPE 4 : NETTOYAGE SUPPLÉMENTAIRE ===" "INFO"

# Nettoyage du cache Windows Store (optionnel)
Try {
    Write-Log "Réinitialisation du cache Windows Store..." "INFO"
    Start-Process "wsreset.exe" -WindowStyle Hidden -Wait -ErrorAction Stop
    Write-Log "Cache Windows Store réinitialisé" "SUCCESS"
} Catch {
    Write-Log "Impossible de réinitialiser le cache du Store : $_" "WARNING"
}

# --- RAPPORT FINAL ---
Write-Log "=== NETTOYAGE TERMINÉ ===" "SUCCESS"
Write-Log "Consultez le fichier de log complet : $LogFile" "INFO"
Write-Log "Un redémarrage peut être nécessaire pour finaliser les changements." "INFO"

# Code de sortie propre pour MDT/SCCM
Exit 0
