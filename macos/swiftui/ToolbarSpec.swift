import Foundation

// Auto-generated from PowerEditor/src/Notepad_plus.cpp toolBarIcons[] & Notepad_plus.rc.
enum ToolbarItem {
    case button(cmd: String, title: String, light: String, lightDis: String, dark: String, darkDis: String)
    case separator
}

enum ToolbarSpec {
    static let items: [ToolbarItem] = [
    ToolbarItem.button(cmd: "IDM_FILE_NEW", title: "New", light: "tb_idm_file_new_light", lightDis: "tb_idm_file_new_light_dis", dark: "tb_idm_file_new_dark", darkDis: "tb_idm_file_new_dark_dis"),
    ToolbarItem.button(cmd: "IDM_FILE_OPEN", title: "Open...", light: "tb_idm_file_open_light", lightDis: "tb_idm_file_open_light_dis", dark: "tb_idm_file_open_dark", darkDis: "tb_idm_file_open_dark_dis"),
    ToolbarItem.button(cmd: "IDM_FILE_SAVE", title: "Save", light: "tb_idm_file_save_light", lightDis: "tb_idm_file_save_light_dis", dark: "tb_idm_file_save_dark", darkDis: "tb_idm_file_save_dark_dis"),
    ToolbarItem.button(cmd: "IDM_FILE_SAVEALL", title: "Save All", light: "tb_idm_file_saveall_light", lightDis: "tb_idm_file_saveall_light_dis", dark: "tb_idm_file_saveall_dark", darkDis: "tb_idm_file_saveall_dark_dis"),
    ToolbarItem.button(cmd: "IDM_FILE_CLOSE", title: "Close", light: "tb_idm_file_close_light", lightDis: "tb_idm_file_close_light_dis", dark: "tb_idm_file_close_dark", darkDis: "tb_idm_file_close_dark_dis"),
    ToolbarItem.button(cmd: "IDM_FILE_CLOSEALL", title: "Close All", light: "tb_idm_file_closeall_light", lightDis: "tb_idm_file_closeall_light_dis", dark: "tb_idm_file_closeall_dark", darkDis: "tb_idm_file_closeall_dark_dis"),
    ToolbarItem.button(cmd: "IDM_FILE_PRINT", title: "Print...", light: "tb_idm_file_print_light", lightDis: "tb_idm_file_print_light_dis", dark: "tb_idm_file_print_dark", darkDis: "tb_idm_file_print_dark_dis"),
    ToolbarItem.separator,
    ToolbarItem.button(cmd: "IDM_EDIT_CUT", title: "Cut", light: "tb_idm_edit_cut_light", lightDis: "tb_idm_edit_cut_light_dis", dark: "tb_idm_edit_cut_dark", darkDis: "tb_idm_edit_cut_dark_dis"),
    ToolbarItem.button(cmd: "IDM_EDIT_COPY", title: "Copy", light: "tb_idm_edit_copy_light", lightDis: "tb_idm_edit_copy_light_dis", dark: "tb_idm_edit_copy_dark", darkDis: "tb_idm_edit_copy_dark_dis"),
    ToolbarItem.button(cmd: "IDM_EDIT_PASTE", title: "Paste", light: "tb_idm_edit_paste_light", lightDis: "tb_idm_edit_paste_light_dis", dark: "tb_idm_edit_paste_dark", darkDis: "tb_idm_edit_paste_dark_dis"),
    ToolbarItem.separator,
    ToolbarItem.button(cmd: "IDM_EDIT_UNDO", title: "Undo", light: "tb_idm_edit_undo_light", lightDis: "tb_idm_edit_undo_light_dis", dark: "tb_idm_edit_undo_dark", darkDis: "tb_idm_edit_undo_dark_dis"),
    ToolbarItem.button(cmd: "IDM_EDIT_REDO", title: "Redo", light: "tb_idm_edit_redo_light", lightDis: "tb_idm_edit_redo_light_dis", dark: "tb_idm_edit_redo_dark", darkDis: "tb_idm_edit_redo_dark_dis"),
    ToolbarItem.separator,
    ToolbarItem.button(cmd: "IDM_SEARCH_FIND", title: "Find...", light: "tb_idm_search_find_light", lightDis: "tb_idm_search_find_light_dis", dark: "tb_idm_search_find_dark", darkDis: "tb_idm_search_find_dark_dis"),
    ToolbarItem.button(cmd: "IDM_SEARCH_REPLACE", title: "Replace...", light: "tb_idm_search_replace_light", lightDis: "tb_idm_search_replace_light_dis", dark: "tb_idm_search_replace_dark", darkDis: "tb_idm_search_replace_dark_dis"),
    ToolbarItem.separator,
    ToolbarItem.button(cmd: "IDM_VIEW_ZOOMIN", title: "Zoom In", light: "tb_idm_view_zoomin_light", lightDis: "tb_idm_view_zoomin_light_dis", dark: "tb_idm_view_zoomin_dark", darkDis: "tb_idm_view_zoomin_dark_dis"),
    ToolbarItem.button(cmd: "IDM_VIEW_ZOOMOUT", title: "Zoom Out", light: "tb_idm_view_zoomout_light", lightDis: "tb_idm_view_zoomout_light_dis", dark: "tb_idm_view_zoomout_dark", darkDis: "tb_idm_view_zoomout_dark_dis"),
    ToolbarItem.separator,
    ToolbarItem.button(cmd: "IDM_VIEW_SYNSCROLLV", title: "Synchronize Vertical Scrolling", light: "tb_idm_view_synscrollv_light", lightDis: "tb_idm_view_synscrollv_light_dis", dark: "tb_idm_view_synscrollv_dark", darkDis: "tb_idm_view_synscrollv_dark_dis"),
    ToolbarItem.button(cmd: "IDM_VIEW_SYNSCROLLH", title: "Synchronize Horizontal Scrolling", light: "tb_idm_view_synscrollh_light", lightDis: "tb_idm_view_synscrollh_light_dis", dark: "tb_idm_view_synscrollh_dark", darkDis: "tb_idm_view_synscrollh_dark_dis"),
    ToolbarItem.separator,
    ToolbarItem.button(cmd: "IDM_VIEW_WRAP", title: "Word wrap", light: "tb_idm_view_wrap_light", lightDis: "tb_idm_view_wrap_light_dis", dark: "tb_idm_view_wrap_dark", darkDis: "tb_idm_view_wrap_dark_dis"),
    ToolbarItem.button(cmd: "IDM_VIEW_ALL_CHARACTERS", title: "Show All Characters", light: "tb_idm_view_all_characters_light", lightDis: "tb_idm_view_all_characters_light_dis", dark: "tb_idm_view_all_characters_dark", darkDis: "tb_idm_view_all_characters_dark_dis"),
    ToolbarItem.button(cmd: "IDM_VIEW_INDENT_GUIDE", title: "Show Indent Guide", light: "tb_idm_view_indent_guide_light", lightDis: "tb_idm_view_indent_guide_light_dis", dark: "tb_idm_view_indent_guide_dark", darkDis: "tb_idm_view_indent_guide_dark_dis"),
    ToolbarItem.separator,
    ToolbarItem.button(cmd: "IDM_LANG_USER_DLG", title: "Define your language...", light: "tb_idm_lang_user_dlg_light", lightDis: "tb_idm_lang_user_dlg_light_dis", dark: "tb_idm_lang_user_dlg_dark", darkDis: "tb_idm_lang_user_dlg_dark_dis"),
    ToolbarItem.button(cmd: "IDM_VIEW_DOC_MAP", title: "Document Map", light: "tb_idm_view_doc_map_light", lightDis: "tb_idm_view_doc_map_light_dis", dark: "tb_idm_view_doc_map_dark", darkDis: "tb_idm_view_doc_map_dark_dis"),
    ToolbarItem.button(cmd: "IDM_VIEW_DOCLIST", title: "Document List", light: "tb_idm_view_doclist_light", lightDis: "tb_idm_view_doclist_light_dis", dark: "tb_idm_view_doclist_dark", darkDis: "tb_idm_view_doclist_dark_dis"),
    ToolbarItem.button(cmd: "IDM_VIEW_FUNC_LIST", title: "Function List", light: "tb_idm_view_func_list_light", lightDis: "tb_idm_view_func_list_light_dis", dark: "tb_idm_view_func_list_dark", darkDis: "tb_idm_view_func_list_dark_dis"),
    ToolbarItem.button(cmd: "IDM_VIEW_FILEBROWSER", title: "Folder as Workspace", light: "tb_idm_view_filebrowser_light", lightDis: "tb_idm_view_filebrowser_light_dis", dark: "tb_idm_view_filebrowser_dark", darkDis: "tb_idm_view_filebrowser_dark_dis"),
    ToolbarItem.separator,
    ToolbarItem.button(cmd: "IDM_VIEW_MONITORING", title: "Monitoring (tail -f)", light: "tb_idm_view_monitoring_light", lightDis: "tb_idm_view_monitoring_light_dis", dark: "tb_idm_view_monitoring_dark", darkDis: "tb_idm_view_monitoring_dark_dis"),
    ToolbarItem.separator,
    ToolbarItem.button(cmd: "IDM_MACRO_STARTRECORDINGMACRO", title: "Start Recording", light: "tb_idm_macro_startrecordingmacro_light", lightDis: "tb_idm_macro_startrecordingmacro_light_dis", dark: "tb_idm_macro_startrecordingmacro_dark", darkDis: "tb_idm_macro_startrecordingmacro_dark_dis"),
    ToolbarItem.button(cmd: "IDM_MACRO_STOPRECORDINGMACRO", title: "Stop Recording", light: "tb_idm_macro_stoprecordingmacro_light", lightDis: "tb_idm_macro_stoprecordingmacro_light_dis", dark: "tb_idm_macro_stoprecordingmacro_dark", darkDis: "tb_idm_macro_stoprecordingmacro_dark_dis"),
    ToolbarItem.button(cmd: "IDM_MACRO_PLAYBACKRECORDEDMACRO", title: "Playback", light: "tb_idm_macro_playbackrecordedmacro_light", lightDis: "tb_idm_macro_playbackrecordedmacro_light_dis", dark: "tb_idm_macro_playbackrecordedmacro_dark", darkDis: "tb_idm_macro_playbackrecordedmacro_dark_dis"),
    ToolbarItem.button(cmd: "IDM_MACRO_RUNMULTIMACRODLG", title: "Run a Macro Multiple Times...", light: "tb_idm_macro_runmultimacrodlg_light", lightDis: "tb_idm_macro_runmultimacrodlg_light_dis", dark: "tb_idm_macro_runmultimacrodlg_dark", darkDis: "tb_idm_macro_runmultimacrodlg_dark_dis"),
    ToolbarItem.button(cmd: "IDM_MACRO_SAVECURRENTMACRO", title: "Save Current Recorded Macro...", light: "tb_idm_macro_savecurrentmacro_light", lightDis: "tb_idm_macro_savecurrentmacro_light_dis", dark: "tb_idm_macro_savecurrentmacro_dark", darkDis: "tb_idm_macro_savecurrentmacro_dark_dis"),
    ]
}
