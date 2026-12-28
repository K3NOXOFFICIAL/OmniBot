package cn.com.omnimind.baselib.llm

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class SceneModelBindingStoreTest {
    @Test
    fun voiceSynthesisAcceptsAModelBinding() {
        assertTrue(SceneModelBindingStore.isValidSceneId("scene.voice"))
        assertFalse(SceneModelBindingStore.isValidSceneId("scene.unknown"))
    }
}
