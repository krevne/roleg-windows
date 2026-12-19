# Alle oppføringar er DWORD 0. ID-ane er stabile nøklar i sikkerheitskopien.
function Get-RolegPlan {
    param([ValidateSet('Windows','Edge')][string]$Scope)
    $cv = 'Software\Microsoft\Windows\CurrentVersion'
    $content = "$cv\ContentDeliveryManager"
    $explorer = "$cv\Explorer\Advanced"
    $search = "$cv\SearchSettings"
    $edge = 'Software\Policies\Microsoft\Edge'

    function New-Choice($Path, $Name, $Label) {
        [pscustomobject]@{ Path = $Path; Name = $Name; Label = $Label }
    }

    if ($Scope -eq 'Edge') {
        New-Choice $edge 'DefaultBrowserSettingsCampaignEnabled' 'Kampanjar for Bing og Edge som standard'
        New-Choice $edge 'SpotlightExperiencesAndRecommendationsEnabled' 'Tips og tilbod om Microsoft-tenester'
        New-Choice $edge 'ShowRecommendationsEnabled' 'Funksjonsforslag i Edge'
        New-Choice $edge 'NewTabPageContentEnabled' 'Nyheitsstraum i nye faner'
        New-Choice $edge 'EdgeShoppingAssistantEnabled' 'Handletips og kupongar'
        New-Choice $edge 'ShowMicrosoftRewards' 'Microsoft Rewards'
        New-Choice $edge 'HubsSidebarEnabled' 'Sidepanel og Copilot i Edge'
        New-Choice $edge 'StartupBoostEnabled' 'Førehandsstart av Edge'
        New-Choice $edge 'BackgroundModeEnabled' 'Bakgrunnsappar etter at Edge er lukka'
        return
    }

    New-Choice $content 'SubscribedContent-310093Enabled' 'Velkomst etter oppdatering'
    New-Choice $content 'SubscribedContent-338389Enabled' 'Tips under bruk'
    New-Choice $content 'SoftLandingEnabled' 'Introduksjonstips'
    New-Choice $content 'SubscribedContent-338388Enabled' 'Appforslag i Start'
    New-Choice $content 'SystemPaneSuggestionsEnabled' 'Forslag i Start'
    New-Choice $content 'SilentInstalledAppsEnabled' 'Automatisk installasjon av foreslegne appar'
    New-Choice $content 'SubscribedContent-338393Enabled' 'Forslag i Innstillingar'
    New-Choice $content 'SubscribedContent-353694Enabled' 'Tilrådingar i Innstillingar'
    New-Choice $content 'SubscribedContent-353696Enabled' 'Tilbod i Innstillingar'
    New-Choice $content 'RotatingLockScreenOverlayEnabled' 'Tips på låseskjermen'
    New-Choice "$cv\UserProfileEngagement" 'ScoobeSystemSettingEnabled' 'Fullfør oppsettet av maskina'
    New-Choice "$cv\Notifications\Settings\Windows.SystemToast.Suggested" 'Enabled' 'Varsel med forslag frå Windows'
    New-Choice "$cv\CDP" 'EnablePromotionalAppsForShare' 'Appreklame i Del'
    New-Choice $explorer 'Start_IrisRecommendations' 'Tips og nye appar i Start'
    New-Choice $explorer 'Start_AccountNotifications' 'Kontoforslag i Start'
    New-Choice $explorer 'ShowSyncProviderNotifications' 'Kampanjebanner i Filutforskar'
    New-Choice $explorer 'TaskbarDa' 'Widgetknappen på oppgåvelinja'
    New-Choice $search 'IsDynamicSearchBoxEnabled' 'Søkjehøgdepunkt'
    New-Choice $search 'IsWebSuggestionsEnabled' 'Nettforslag i Windows-søk'
    New-Choice $search 'IsStoreSuggestionsEnabled' 'Store-forslag i Windows-søk'
}
