import { create } from 'zustand'

/** 对话搜索全屏页：侧边栏搜索入口打开，返回按钮关闭。 */
export const useConversationSearch = create(() => ({ open: false }))

export const openConversationSearch = () => useConversationSearch.setState({ open: true })

export const closeConversationSearch = () => useConversationSearch.setState({ open: false })
