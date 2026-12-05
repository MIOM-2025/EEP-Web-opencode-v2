package funkin.backend.scripting.events.gameplay;

// [web-exclude] 官方新增功能，依赖本项目 libs.xml 未引入的库 / web 下用不到；仅 web 构建排除，文件保留。
#if !web

import funkin.backend.utils.FunkinParentDisabler.ParentDisableable;

final class PauseGameEvent extends CancellableEvent {
	/**
	 * List of ParentDisableable instances that FunkinParentDisabler will exclude from
	 * its disabling list on instanciation. Instances in the list will startDelay enabled.
	 */
	public var excludeList:Array<ParentDisableable>;

	/**
	 * Whether the pause will be allowed to trigger the Gitaroo pause menu easter egg.
	 */
	public var allowGitaroo:Bool;
}
#end
