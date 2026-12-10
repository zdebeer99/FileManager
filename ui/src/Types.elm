module Types exposing (..)

{-| The application state and messages, shared by Main (update) and View.
-}

import Array exposing (Array)
import Browser.Dom as Dom
import Columns exposing (Column)
import Dict exposing (Dict)
import Item exposing (Item)
import Json.Decode as D
import Keys exposing (Keymap, UserBinding)
import Path
import Set exposing (Set)
import Settings exposing (Settings)
import Time



-- TABS


{-| How a folder is shown (FR-VIEW-01). Saved per folder with Save View.
-}
type alias FolderView =
    { columns : List ( Column, Float )

    -- (column, descending); the first is the main sort, the second breaks ties.
    , sort : List ( Column, Bool )
    , foldersFirst : Bool
    , showHidden : Bool
    }


type Status
    = Idle
    | Loading
    | Loaded
    | Failed String String


type alias Tab =
    { id : Int
    , path : String

    -- The topic open in the Topics view while this tab is active (REQ-041).
    , topic : Maybe Int
    , back : List String
    , forward : List String

    -- Every item by name; all items in sort order; the items shown after filters.
    , items : Dict String Item
    , ordered : List Item
    , visible : Array Item
    , hiddenCount : Int
    , folderCount : Int

    -- Items that would be shown without the Quick Filter and column filters.
    , unfilteredCount : Int
    , status : Status

    -- The dir_list request whose results this tab accepts.
    , req : Int
    , chunks : Int

    -- Selected item names.
    , selected : Set String
    , cursor : Int
    , anchor : Int
    , scrollTop : Float
    , view : FolderView

    -- The saved (or default) view, to show when the current view has changes.
    , savedView : FolderView

    -- The folder whose saved view applies; Nothing means the default view.
    , viewSource : Maybe String
    , filter : String

    -- Column name -> the values left checked in its filter drop-down.
    , columnFilters : Dict String (Set String)

    -- Name of the item to select once the listing is loaded (FR-NAV-03).
    , pendingSelect : Maybe String

    -- Set for a Quick Find results tab (FR-FIND-01); `path` is the search root.
    , search : Maybe Search
    }


{-| A Quick Find search and its progress (FR-FIND-03).
-}
type alias Search =
    { query : String

    -- The find_start request; also the id used to cancel it.
    , id : Int
    , running : Bool
    , scanned : Int
    , found : Int
    , truncated : Bool
    , cancelled : Bool
    , millis : Int

    -- Locate…: the missing bookmark the chosen result becomes the new target of (FR-BM-03).
    , relink : Maybe Bookmark
    }



-- BACKEND REQUESTS


type Request
    = ReqInit
    | ReqList Int
    | ReqView Int String
    | ReqResolve Int
    | ReqSubfolders SubfolderUse
    | ReqFreeSpace String
    | ReqBookmarks
    | ReqBookmarkEdit
    | ReqTopics
    | ReqTopicEdit
    | ReqOpenWith String
    | ReqOpenedWith
    | ReqQuickAccess
    | ReqWindow
    | ReqSettingSaved
    | ReqViewSaved Int String
    | ReqViewReset Int String
    | ReqOpenSettingsFile
    | ReqOpen
    | ReqIgnore
    | ReqJobStart
    | ReqRename Int
    | ReqCreate Int Bool
    | ReqUndo
    | ReqCopied String
    | ReqTemplates
    | ReqTemplatesFolder (Maybe (List String))
    | ReqClipboard Bool
    | ReqShortcuts Int
    | ReqFind Int
    | ReqKeybindings
    | ReqToolbar
    | ReqOpenReturnedFile
    | ReqLocate Bookmark
    | ReqColours
    | ReqExported
    | ReqEditorInfo
    | ReqIcons
    | ReqFavList
    | ReqColourSet


type SubfolderUse
    = ForCrumb String
    | ForComplete String
    | ForTree String
    | ForPalette String



-- MENUS AND POPUPS


type MenuEntry
    = Action { label : String, key : String, msg : Maybe Msg, checked : Maybe Bool }
    | Submenu String (List MenuEntry)
    | Separator
      -- The folder colour palette (spec 6.4.5): the folders it colours and their current colour.
    | ColourPalette (List String) (Maybe String)
      -- An entry with an icon, such as a bookmark in a Bookmark Bar group (REQ-017).
    | IconAction { icon : MenuIcon, label : String, msg : Msg }


{-| A menu entry's icon: a system icon's image when there is one, else a
built-in icon class.
-}
type alias MenuIcon =
    { url : Maybe String, builtin : String }


{-| The open Menu Bar menu, the highlighted entry and, inside a submenu,
the highlighted submenu entry.
-}
type alias MenuBarState =
    { index : Int
    , active : Int
    , sub : Maybe Int
    }


type Popup
    = MenuPopup { x : Float, y : Float, entries : List MenuEntry }
    | ColumnFilterPopup ColumnFilterState


type alias ColumnFilterState =
    { column : Column
    , x : Float
    , y : Float
    , search : String

    -- Every value in the column with its item count, in display order.
    , values : List ( String, Int )
    , checked : Set String
    , now : Time.Posix

    -- Size column: a custom "between" range, as typed (FR-CF-01).
    , rangeFrom : String
    , rangeTo : String
    }


type Dialog
    = BookmarkDialog BookmarkForm
    | NewItemDialog NewItemForm
    | ConfirmDialog Confirm
    | ShortcutsDialog ShortcutsState
    | ToolbarDialog ToolbarForm
    | TopicDialog TopicForm
    | TopicFolderDialog TopicFolderForm
    | OpenWithDialog OpenWithState
    | SettingsDialog SettingsState


{-| The settings page (REQ-038): the section shown.
-}
type alias SettingsState =
    { section : String }


{-| Open With on Linux (FR-OPEN-02): the apps for the file's type, and all
other apps when _Show all apps_ is on. Windows shows its own dialog instead.
-}
type alias OpenWithState =
    { path : String
    , apps : List OpenWithApp
    , others : List OpenWithApp
    , showAll : Bool
    }


type alias OpenWithApp =
    { id : String
    , name : String
    , default : Bool
    }


{-| New Topic and Edit Topic (REQ-021). A new topic starts with `folders`.
-}
type alias TopicForm =
    { index : Maybe Int
    , title : String
    , description : String
    , folders : List String
    , archived : Bool
    , error : Maybe String
    }


{-| Editing one folder of a topic (REQ-023): the name shown for it and its path.
-}
type alias TopicFolderForm =
    { topic : Int
    , path : String
    , newPath : String
    , name : String
    , error : Maybe String
    }


{-| Help › Keyboard Shortcuts (FR-KEY-04).
-}
type alias ShortcutsState =
    { search : String

    -- The command whose new key is being recorded, and the keys pressed so far.
    , recording : Maybe { command : String, strokes : List String, seq : Int }

    -- A recorded key waiting for Save, with the command it would be taken from.
    , proposal : Maybe { command : String, key : String }
    }


{-| Customise Toolbar (FR-TB-02).
-}
type alias ToolbarForm =
    { style : String
    , items : List String
    , active : Int
    , search : String
    }


{-| The toolbar from toolbar.toml (FR-TB-01).
-}
type alias ToolbarConfig =
    { style : String
    , items : List String
    , defaults : List String
    , file : String
    }



-- COMMAND PALETTE


{-| The command palette (spec 6.9). The first character of `text` picks the mode.
-}
type alias Palette =
    { text : String
    , active : Int
    , results : List PaletteItem

    -- Path mode: the folder whose sub-folders are in `subfolders`.
    , listed : String
    , subfolders : List Path.Crumb
    }


type alias PaletteItem =
    { label : String
    , detail : String
    , key : String
    , icon : String

    -- Positions of the matched letters in `label` (FR-CMD-03).
    , hits : List Int
    , action : PaletteAction
    }


type PaletteAction
    = PalCommand String Command
    | PalFolder String
    | PalFile String
    | PalBookmark Bookmark
    | PalTab Int
    | PalFind String


type NewKind
    = NewFile
    | NewShortcut
    | NewWebLink
    | NewFromTemplate String


{-| A template from the templates folder (spec 6.8).
-}
type alias Template =
    { name : String
    , path : String
    , isDir : Bool
    , group : List String
    , needsName : Bool
    }


{-| Where dragged items can be dropped (FR-COPY-06, FR-BB-03).
-}
type DropTarget
    = DropFolder String
    | DropBookmarkBar
      -- A topic in the Topics view (REQ-021): dropped folders are added to it.
    | DropTopic Int


type alias DragState =
    { paths : List String
    , names : List String
    , startX : Float
    , startY : Float
    , x : Float
    , y : Float
    , moved : Bool
    , target : Maybe DropTarget

    -- Drags from the Favourites view copy unless Shift is held (FR-FAV-03).
    , copyByDefault : Bool
    }


{-| Modifier keys when the mouse button is released.
-}
type alias DropMods =
    { ctrl : Bool
    , shift : Bool
    , alt : Bool

    -- The `data-drop` value of the element under the pointer, if any.
    , under : Maybe String

    -- The `data-bm-drop` value there: where a dragged bookmark goes (REQ-007).
    , bookmarkUnder : Maybe String

    -- The `data-order-drop` value there: where a dragged topic, topic folder or Favourites group goes (REQ-021, REQ-023, REQ-029).
    , orderUnder : Maybe String
    }


{-| Where a dragged bookmark is dropped (REQ-007): before another bookmark
(taking its group), or at the end of a group.
-}
type BookmarkDrop
    = BeforeBookmark Int (List String)
    | IntoGroup (List String)


type alias NewItemForm =
    { kind : NewKind
    , name : String
    , target : String
    , error : Maybe String
    }


{-| A yes/no question. `onConfirm` runs when the user agrees.
-}
type alias Confirm =
    { title : String
    , lines : List String
    , confirmLabel : String
    , onConfirm : Msg
    , danger : Bool
    }



-- FILE OPERATIONS


{-| Progress of a background job, as sent by the backend (FR-OP-03).
-}
type alias JobStatus =
    { id : Int
    , kind : String
    , state : String
    , permanent : Bool
    , count : Int
    , first : String
    , dest : Maybe String
    , doneItems : Int
    , totalItems : Int
    , doneBytes : Int
    , totalBytes : Int
    , current : String
    , elapsedMs : Int
    , errors : List JobError
    }


type alias JobError =
    { path : String

    -- The folder the item was going into, for Retry (FR-OP-04).
    , dest : Maybe String
    , message : String
    , code : String
    }


type alias FileInfo =
    { name : String
    , path : String
    , size : Int
    , modified : Maybe Int
    , isDir : Bool
    }


{-| A name conflict a job is waiting on (FR-COPY-04).
-}
type alias Conflict =
    { jobId : Int
    , source : FileInfo
    , target : FileInfo
    , applyToAll : Bool
    }


{-| In-place rename (FR-REN-01). `step` counts F2 presses.
-}
type alias RenameState =
    { tabId : Int

    -- The item's id in its tab (Item.id).
    , key : String
    , original : String
    , text : String
    , error : Maybe String
    , step : Int
    }


{-| Items cut or copied inside File Catalog.
-}
type alias Clipboard =
    { paths : List String
    , cut : Bool
    }


type alias BookmarkForm =
    { index : Maybe Int
    , name : String
    , target : String
    , group : String
    , error : Maybe String

    -- The group drop-down (spec 6.4.2): open or not, and the highlighted choice.
    , groupOpen : Bool
    , groupActive : Int
    }



-- SIDEBAR AND BOOKMARKS


{-| A topic from topics.toml (REQ-021): related folders under one title.
-}
type alias Topic =
    { index : Int
    , title : String
    , description : String
    , folders : List TopicFolder
    , archived : Bool
    }


{-| A folder in a topic, with the name shown for it ("" shows the folder's own name).
-}
type alias TopicFolder =
    { path : String
    , name : String
    }


{-| The colours a folder can have (spec 6.4.5); the same names as colours.toml.
-}
folderColours : List String
folderColours =
    [ "red", "orange", "yellow", "green", "teal", "blue", "purple", "pink", "grey" ]


{-| The choices in the bookmark dialog's group drop-down (spec 6.4.2): the
existing groups that contain the typed text, then the typed text itself when
it would be a new group. Groups are written as in the dialog: "bar/Legal".
-}
groupChoices : Model -> String -> List String
groupChoices model typed =
    let
        wanted =
            String.split "/" typed |> List.map String.trim |> List.filter ((/=) "")

        key =
            String.join "/" wanted

        existing =
            model.bookmarks
                |> List.concatMap (\b -> List.map (\n -> String.join "/" (List.take n b.group)) (List.range 1 (List.length b.group)))
                |> (::) "bar"
                |> List.foldl
                    (\g acc ->
                        if List.member g acc then
                            acc

                        else
                            acc ++ [ g ]
                    )
                    []
                |> List.sort

        matches =
            List.filter (\g -> String.contains (String.toLower key) (String.toLower g)) existing
    in
    if key == "" || List.member key existing then
        matches

    else
        matches ++ [ key ]


{-| The Favourites view showing the contents of a favourite or a folder below
it (spec 5.7). `root` is the favourite it started from, so Up stops there.
-}
type alias FavBrowse =
    { root : String
    , path : String
    , items : Dict String Item
    , req : Int
    , loading : Bool
    , error : Maybe String
    , selected : Maybe String
    }


{-| The key the backend knows an item's system icon by: folders share one,
files share one per extension, and (where the platform has them) programs
and shortcuts each have their own. Online-only files never get their own,
so reading the icon can't download them.
-}
iconKey : Model -> Item -> String
iconKey model item =
    let
        own =
            model.perFileIcons
                && item.sync
                /= Item.SyncOnlineOnly
                && (item.kind == Item.Shortcut || List.member item.ext [ "exe", "ico", "lnk" ])
    in
    if item.isDir then
        "folder"

    else if own then
        "file:" ++ item.path

    else
        "ext:" ++ item.ext


{-| The system icon key for a bookmark: a folder, a web link, or a file's type.
-}
bookmarkIconKey : Bookmark -> Maybe String
bookmarkIconKey b =
    case b.kind of
        "folder" ->
            Just "folder"

        "url" ->
            Just "ext:url"

        _ ->
            let
                name =
                    b.target |> String.replace "\\" "/" |> String.split "/" |> List.reverse |> List.head |> Maybe.withDefault ""
            in
            case List.reverse (String.split "." name) of
                ext :: _ :: _ ->
                    Just ("ext:" ++ String.toLower ext)

                _ ->
                    Just "ext:"


type SidebarMode
    = TreeMode
    | FavouritesMode
    | BookmarksMode
    | TopicsMode


type alias Root =
    { name : String
    , path : String
    , kind : String

    -- For online drives (REQ-028): "dropbox", "onedrive", "gdrive" or "proton"; else "".
    , provider : String
    }


{-| A folder from the file manager's Quick access list (REQ-029).
-}
type alias Place =
    { name : String
    , path : String
    }


{-| The Favourites view's groups (REQ-029), in their default order.
-}
favouriteGroupIds : List String
favouriteGroupIds =
    [ "quick", "favourites", "cloud", "drives", "network" ]


{-| The online drive a path is in, if any: the deepest one (REQ-028).
-}
cloudRootOf : Model -> String -> Maybe Root
cloudRootOf model path =
    model.roots
        |> List.filter (\r -> r.kind == "cloud" && Path.isInside model.sep r.path path)
        |> List.sortBy (\r -> negate (String.length r.path))
        |> List.head


type alias Bookmark =
    { index : Int
    , name : String
    , target : String
    , kind : String
    , group : List String
    , exists : Bool
    }


type alias Favourite =
    { path : String
    , exists : Bool
    }


type Drag
    = ResizeColumn Column Float Float
    | MoveColumn { column : Column, startX : Float, moved : Bool, target : Maybe Column, shift : Bool }
    | ResizeSidebar { startX : Float, startWidth : Float, width : Float }
    | DragItems DragState
      -- Reordering tabs (FR-TAB-02): the dragged tab and the tab under the pointer.
    | MoveTab { tabId : Int, startX : Float, moved : Bool, over : Maybe Int }
      -- Reordering bookmarks and moving them between groups (REQ-007).
    | MoveBookmark { index : Int, name : String, startX : Float, startY : Float, x : Float, y : Float, moved : Bool, over : Maybe BookmarkDrop }
      -- Reordering topics (REQ-021).
    | MoveTopic { index : Int, title : String, startX : Float, startY : Float, x : Float, y : Float, moved : Bool }
      -- Reordering the Favourites view's groups (REQ-029).
    | MoveFavGroup { group : String, label : String, startX : Float, startY : Float, x : Float, y : Float, moved : Bool }
      -- Reordering the folders of an open topic (REQ-023).
    | MoveTopicFolder { topic : Int, path : String, label : String, startX : Float, startY : Float, x : Float, y : Float, moved : Bool }


type Region
    = RegionSidebar
    | RegionList
    | RegionFilter


type Address
    = ShowCrumbs
    | Editing String (Maybe String)



-- MODEL


type alias Model =
    { booted : Bool
    , bootError : Maybe String
    , nextReq : Int
    , requests : Dict Int Request
    , home : String
    , sep : String
    , syncSupported : Bool
    , version : String
    , settingsFile : String
    , bookmarksFile : String
    , settings : Settings

    -- settings.toml as the backend sent it, for the settings page (REQ-038).
    , settingsRaw : D.Value
    , zone : Time.Zone
    , tabs : List Tab
    , active : Int
    , nextTabId : Int
    , closedTabs : List String
    , recent : List String
    , address : Address
    , viewportHeight : Float

    -- The window size, so menus can be kept on screen (FR-MENU-02).
    , windowHeight : Float
    , windowWidth : Float
    , freeSpace : Maybe Int
    , message : Maybe String
    , messageSeq : Int
    , warnings : List String
    , typeahead : String
    , typeaheadSeq : Int
    , firstListingMarked : Bool
    , menuBar : Maybe MenuBarState
    , altAlone : Bool
    , popup : Maybe Popup
    , dialog : Maybe Dialog
    , drag : Maybe Drag
    , region : Region
    , roots : List Root
    , treeChildren : Dict String (List Path.Crumb)
    , treeExpanded : Set String
    , treeCursor : Maybe String
    , favourites : List Favourite

    -- The Favourites view browsing inside a favourite (spec 5.7); Nothing shows the list.
    , favBrowse : Maybe FavBrowse
    , bookmarks : List Bookmark
    , bookmarkWarnings : List String

    -- System icons (FR-ICON-02): icon key -> data: URL, the keys already asked
    -- for, and whether programs and shortcuts can have their own icon.
    , systemIcons : Dict String String
    , iconsAsked : Set String
    , perFileIcons : Bool

    -- The text editor for "Open with …" (FR-OPEN-06); "" when none was found.
    , editorName : String

    -- Folder colours (spec 6.4.5): folder path -> colour name, from colours.toml.
    , folderColours : Dict String String
    , colourWarnings : List String
    , bookmarkSearch : String

    -- Bookmark groups folded in the sidebar (spec 5.7), as "bar/Legal".
    , foldedGroups : Set String

    -- Topics (REQ-021): from topics.toml, the search text, the open topic
    -- (by index) and whether the Archived group is shown.
    , topics : List Topic
    , topicWarnings : List String
    , topicSearch : String
    , openTopic : Maybe Int
    , archivedTopicsOpen : Bool

    -- The Favourites view (REQ-029): the OS Quick access folders, and the group order.
    , quickAccess : List Place

    -- Whether the window is maximised, for the Maximise / Restore button (spec 5.1).
    , maximized : Bool

    -- Whether the tabs are wider than the tab strip, so ◀ ▶ are shown (REQ-042).
    , tabsOverflow : Bool
    , favouriteGroups : List String
    , clipboard : Maybe Clipboard
    , jobs : Dict Int JobStatus
    , jobsPanel : Bool
    , conflicts : List Conflict
    , rename : Maybe RenameState
    , pendingRename : Maybe String
    , templates : List Template
    , templatesFolder : String
    , now : Time.Posix

    -- Key bindings (spec 6.10): the defaults with keybindings.toml applied.
    , keymap : Keymap
    , userBindings : List UserBinding
    , keyWarnings : List String

    -- The first key of a chord, waiting for the second (FR-KEY-02).
    , chord : Maybe String
    , palette : Maybe Palette

    -- Palette picks and Quick Find searches, most recent first (FR-CMD-03, FR-FIND-06).
    , paletteHistory : List String
    , findHistory : List String
    , toolbar : ToolbarConfig
    , toolbarWarnings : List String
    }



-- MESSAGES


type Msg
    = FromBackend D.Value
    | GotZone Time.Zone
    | KeyCommand Command
    | KeyOther
    | AltDown
    | KeyUp String
    | ListScrolled Float Float
    | GotListViewport (Result Dom.Error Dom.Viewport)
    | WindowResized Float Float
      -- The window buttons in File Catalog's own title bar (spec 5.1): "minimize", "maximize", "close".
    | WindowControl String
      -- The tab strip (REQ-042): scroll by this many pixels; its measured size.
    | ScrollTabs Float
    | TabStripMeasured (Result Dom.Error ( Float, Float ))
    | RowClicked Int Mods
    | RowActivated Int
    | RowMiddleClicked Int
    | NavigateTo String
    | NavigateNewTab String
    | OpenPath String
    | ActivateTab Int
    | CloseTab Int
    | NewTab
    | Retry
    | StartEditAddress
    | AddressInput String
    | AddressKey String
    | AddressBlur
    | OpenCrumbMenu String Float Float
    | ClosePopups
    | HideMessage Int
    | ClearTypeahead Int
    | NoOp
      -- Menu Bar
    | MenuBarClick Int
    | MenuBarHover Int
    | MenuItemHover Int (Maybe Int)
    | MenuRun Msg
      -- Quick Filter
    | FilterInput String
    | FilterKey String
      -- Columns
    | HeaderMouseDown Column Float Bool
    | HeaderResizeStart Column Float
    | HeaderEnter Column
    | MouseMove Float Float
    | MouseUp DropMods
    | ItemMouseDown Int Float Float
    | DragOver (Maybe DropTarget)
    | DragLeftWindow
    | CreateFromTemplate Template
    | GotTime Time.Posix
    | HeaderContext Float Float
    | ToggleColumn Column
    | OpenColumnFilter Column Float Float
    | ColumnFilterReady Column Float Float Time.Posix
    | ColumnFilterSearch String
    | ColumnFilterToggle (List String)
    | ColumnFilterSelectAll
    | ColumnFilterQuick String
    | ColumnFilterApply
    | ColumnFilterClear
    | ColumnFilterRange Bool String
    | SaveViewMenu Float Float
      -- Sidebar
    | TreeToggle String
    | TreeOpen String
    | SidebarResizeStart Float
    | ItemContextMenu (List MenuEntry) Float Float
    | BookmarkSearch String
      -- Topics (REQ-021)
    | TopicEditOp (List ( String, D.Value ))
    | TopicSearch String
    | OpenTopic Int
    | CloseTopic
    | ToggleArchivedTopics
    | EditTopic (Maybe Int) (List String)
    | TopicTitle String
    | TopicDescription String
    | TopicSubmit
    | DeleteTopic Int
    | RemoveTopic Int
    | TopicMouseDown Int String Float Float
    | TopicFolderMouseDown Int String String Float Float
    | EditTopicFolder Int TopicFolder
    | TopicFolderPath String
    | TopicFolderName String
    | TopicFolderSubmit
    | TopicFolderRemove
    | OpenWithPick String
    | OpenWithShowAll
    | FavGroupMouseDown String String Float Float
      -- The settings page (REQ-038)
    | SettingsSection String
    | SettingChange String D.Value
    | ToggleBookmarkGroup String
    | BookmarkMouseDown Int String Float Float
    | BookmarkDragOver (Maybe BookmarkDrop)
    | FavBrowseTo String String
    | FavUp
    | FavHome
    | FavSelect String
    | FavMouseDown String String Float Float
    | OpenBookmark Bookmark Bool
    | BookmarkEditOp (List ( String, D.Value ))
    | EditBookmark Bookmark
    | LocateBookmark Bookmark
    | SetFolderColour (List String) (Maybe String)
    | OpenInEditor (List String)
    | ClipboardPaths Bool (List String)
    | TabMouseDown Int Float
    | TabHover Int
    | RegionFocused Region
      -- Bookmark dialog
    | DialogName String
    | DialogTarget String
    | DialogGroup String
    | DialogGroupOpen Bool
    | DialogGroupKey String
    | DialogGroupPick String
    | DialogSubmit
    | DialogCancel
      -- File operations
    | RowContext Int Float Float
    | ListContext Float Float
    | ItemMenuAt Float Float
    | RenameInput String
    | RenameKey String
    | RenameBlur
    | ApplyRename
    | ConflictApplyAll Bool
    | ConflictAnswer String
    | StartJob String (List String) (Maybe String) Bool
    | JobCancel Int
    | JobRetry Int (List JobError)
    | JobSkip Int (List JobError)
    | JobPause Int Bool
    | ToggleJobsPanel
    | ClearFinishedJobs
    | RevealPath String
    | NewItemName String
    | NewItemTarget String
    | NewItemSubmit
    | ConfirmYes
      -- Key bindings
    | KeyChord String
    | KeyChordMiss String
      -- Command palette and Quick Find
    | StartFind String Time.Posix
    | PaletteInput String
    | PaletteKey String Bool
    | PaletteRun Int Bool
    | PaletteHover Int
      -- Keyboard Shortcuts editor
    | ShortcutsSearch String
    | ShortcutsRecord String
    | KeyRecorded String
    | RecordDone Int
    | ShortcutsSave
    | ShortcutsDiscard
    | ShortcutsRemove String String
    | ShortcutsReset String
      -- Customise Toolbar
    | ToolbarContext Float Float
    | ToolbarPick Int
    | ToolbarMove Int
    | ToolbarRemove
    | ToolbarAdd String
    | ToolbarStyle String
    | ToolbarSearch String
    | ToolbarSave
    | ToolbarDefaults


type Command
    = CmdBack
    | CmdForward
    | CmdUp
    | CmdHome
    | CmdRefresh
    | CmdEditAddress
    | CmdNewTab
    | CmdCloseTab
    | CmdReopenTab
    | CmdDuplicateTab
    | CmdNextTab
    | CmdPrevTab
    | CmdGotoTab Int
    | CmdToggleHidden
    | CmdSelectAll
    | CmdSelectNone
    | CmdInvertSelection
    | CmdOpen
    | CmdOpenNewTab
    | CmdMove Int Bool Bool
    | CmdPage Int Bool Bool
    | CmdEdge Bool Bool
    | CmdLeft
    | CmdRight
    | CmdToggleSelect
    | CmdEscape
    | CmdTypeahead String
    | CmdFocusFilter
    | CmdClearFilters
    | CmdSaveView Bool
    | CmdResetView
    | CmdOpenViewFile
    | CmdSortBy Column
    | CmdSortDirection Bool
    | CmdToggleFoldersFirst
    | CmdSetting String Bool
    | CmdSetTheme String
    | CmdSetStyle String
    | CmdSetLayout String
    | CmdToggleSystemTitleBar
    | CmdSetIcons String
    | CmdToggleSidebar
    | CmdSidebarMode SidebarMode
    | CmdSidebarSide String
    | CmdBookmarkFolder
    | CmdBookmarkItem
    | CmdTogglePin
    | CmdOpenSettingsFile
    | CmdSettingsPage
    | CmdOpenBookmarksFile
    | CmdOpenLogFolder
    | CmdAbout
    | CmdExit
    | CmdMenuBar
    | CmdMenuMnemonic Int
    | CmdFocusRegion Bool
    | CmdCut
    | CmdCopy
    | CmdPaste
    | CmdDuplicate
    | CmdCopyPath
    | CmdRename
    | CmdDelete Bool
    | CmdNewFolder
    | CmdNewItem NewKind
    | CmdUndo
    | CmdOpenTerminal
    | CmdOpenInEditor
    | CmdOpenWith
    | CmdCreateShortcut
    | CmdExportFileList
    | CmdOpenFolderInEditor
    | CmdReveal
    | CmdItemMenu
    | CmdPasteShortcut
    | CmdNewFromTemplate
    | CmdSaveAsTemplate
    | CmdEditTemplates
    | CmdPalette String
    | CmdShortcuts
    | CmdOpenKeybindingsFile
    | CmdOpenToolbarFile
    | CmdCustomiseToolbar
    | CmdToggleSetting String
    | CmdOpenBookmarkNamed String
    | CmdGoto String
    | CmdCopyName
    | CmdToggleJobs


type alias Mods =
    { ctrl : Bool
    , shift : Bool
    }



-- CONSTANTS


{-| Comfortable rows (REQ-018); must match `.row` in styles.css.
-}
rowHeight : Float
rowHeight =
    28


headerHeight : Float
headerHeight =
    28


listId : String
listId =
    "list"


addressInputId : String
addressInputId =
    "address-input"


filterInputId : String
filterInputId =
    "filter-input"


sidebarId : String
sidebarId =
    "sidebar"


sidebarBodyId : String
sidebarBodyId =
    "sidebar-body"


treeCursorId : String
treeCursorId =
    "tree-cursor"


dialogFirstInputId : String
dialogFirstInputId =
    "dialog-name"


renameInputId : String
renameInputId =
    "rename-input"


paletteInputId : String
paletteInputId =
    "palette-input"


shortcutsDialogId : String
shortcutsDialogId =
    "shortcuts-dialog"


shortcutsSearchId : String
shortcutsSearchId =
    "shortcuts-search"


sidebarModeName : SidebarMode -> String
sidebarModeName mode =
    case mode of
        TreeMode ->
            "tree"

        FavouritesMode ->
            "favourites"

        BookmarksMode ->
            "bookmarks"

        TopicsMode ->
            "topics"


sidebarModeFromString : String -> SidebarMode
sidebarModeFromString s =
    case s of
        "favourites" ->
            FavouritesMode

        "bookmarks" ->
            BookmarksMode

        "topics" ->
            TopicsMode

        _ ->
            TreeMode



-- HELPERS


activeTab : Model -> Maybe Tab
activeTab model =
    findTab model.active model


findTab : Int -> Model -> Maybe Tab
findTab tabId model =
    List.filter (\tab -> tab.id == tabId) model.tabs |> List.head


replaceTab : Tab -> Model -> Model
replaceTab tab model =
    { model
        | tabs =
            List.map
                (\t ->
                    if t.id == tab.id then
                        tab

                    else
                        t
                )
                model.tabs
    }


{-| True when the Quick Filter or a column filter hides items (FR-QF-06).
-}
isFiltering : Tab -> Bool
isFiltering tab =
    String.trim tab.filter /= "" || not (Dict.isEmpty tab.columnFilters)


tabStripId : String
tabStripId =
    "tab-strip"


tabElementId : Int -> String
tabElementId id =
    "tab-" ++ String.fromInt id
