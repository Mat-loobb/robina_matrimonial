import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';
import 'post_model.dart';
import 'social_service.dart';

class CommentsSheet extends StatefulWidget {
  final PostModel post;
  final Function(CommentModel) onCommentAdded;

  const CommentsSheet({
    super.key,
    required this.post,
    required this.onCommentAdded,
  });

  @override
  State<CommentsSheet> createState() => _CommentsSheetState();
}

class _CommentsSheetState extends State<CommentsSheet> {
  final TextEditingController _ctrl = TextEditingController();
  final FocusNode _focus = FocusNode();
  final ScrollController _scrollCtrl = ScrollController();

  List<CommentModel> _comments = [];
  bool _isLoading = true;
  bool _isSending = false;

  // Reply state
  CommentModel? _replyingTo;

  @override
  void initState() {
    super.initState();
    _loadComments();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _focus.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadComments() async {
    setState(() => _isLoading = true);
    final comments = await SocialService.getComments(widget.post.id);
    if (mounted) setState(() { _comments = comments; _isLoading = false; });
  }

  void _startReply(CommentModel comment) {
    setState(() => _replyingTo = comment);
    _ctrl.text = '';
    _focus.requestFocus();
  }

  void _cancelReply() {
    setState(() => _replyingTo = null);
    _ctrl.clear();
  }

  Future<void> _sendComment() async {
    final text = _ctrl.text.trim();
    if (text.isEmpty || _isSending) return;

    setState(() => _isSending = true);
    _ctrl.clear();

    final comment = await SocialService.addComment(
      widget.post.id,
      text,
      parentId: _replyingTo?.id,
    );

    if (!mounted) return;
    setState(() => _isSending = false);

    if (comment != null) {
      if (_replyingTo != null) {
        // Add reply to parent comment
        final idx = _comments.indexWhere((c) => c.id == _replyingTo!.id);
        if (idx != -1) {
          final parent = _comments[idx];
          final updatedReplies = [...parent.replies, comment];
          _comments[idx] = CommentModel(
            id: parent.id,
            userId: parent.userId,
            userName: parent.userName,
            userPhotoUrl: parent.userPhotoUrl,
            text: parent.text,
            likeCount: parent.likeCount,
            isLiked: parent.isLiked,
            isMine: parent.isMine,
            replies: updatedReplies,
            createdAt: parent.createdAt,
          );
        }
        setState(() => _replyingTo = null);
      } else {
        setState(() => _comments.insert(0, comment));
        widget.onCommentAdded(comment);
      }
    }

    _focus.unfocus();
  }

  Future<void> _toggleCommentLike(CommentModel comment, {String? parentId}) async {
    final result = await SocialService.toggleCommentLike(comment.id);
    if (!mounted || result == null) return;

    setState(() {
      if (parentId != null) {
        // Reply like
        final parentIdx = _comments.indexWhere((c) => c.id == parentId);
        if (parentIdx != -1) {
          final parent = _comments[parentIdx];
          final updatedReplies = parent.replies.map((r) {
            if (r.id == comment.id) {
              return r.copyWith(
                isLiked: result['liked'],
                likeCount: result['like_count'],
              );
            }
            return r;
          }).toList();
          _comments[parentIdx] = CommentModel(
            id: parent.id,
            userId: parent.userId,
            userName: parent.userName,
            userPhotoUrl: parent.userPhotoUrl,
            text: parent.text,
            likeCount: parent.likeCount,
            isLiked: parent.isLiked,
            isMine: parent.isMine,
            replies: updatedReplies,
            createdAt: parent.createdAt,
          );
        }
      } else {
        // Top-level comment like
        final idx = _comments.indexWhere((c) => c.id == comment.id);
        if (idx != -1) {
          _comments[idx] = _comments[idx].copyWith(
            isLiked: result['liked'],
            likeCount: result['like_count'],
          );
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        height: MediaQuery.of(context).size.height * 0.78,
        decoration: const BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          children: [
            // Handle
            Container(
              margin: const EdgeInsets.only(top: 10),
              width: 36, height: 4,
              decoration: BoxDecoration(
                  color: AppColors.grey300,
                  borderRadius: BorderRadius.circular(2)),
            ),

            // Title
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 8, 8),
              child: Row(children: [
                Text(
                  'Comments (${widget.post.commentCount})',
                  style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppColors.black),
                ),
                const Spacer(),
                IconButton(
                  icon: const Icon(Icons.close_rounded,
                      size: 20, color: AppColors.grey500),
                  onPressed: () => Navigator.pop(context),
                ),
              ]),
            ),

            const Divider(height: 1, color: AppColors.grey200),

            // Comments list
            Expanded(
              child: _isLoading
                  ? const Center(
                  child: CircularProgressIndicator(color: AppColors.primary))
                  : _comments.isEmpty
                  ? const Center(
                  child: Text('No comments yet. Be the first!',
                      style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 13,
                          color: AppColors.grey500)))
                  : ListView.builder(
                controller: _scrollCtrl,
                padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
                itemCount: _comments.length,
                itemBuilder: (_, i) => _CommentTile(
                  comment: _comments[i],
                  onReply: () => _startReply(_comments[i]),
                  onLike: () => _toggleCommentLike(_comments[i]),
                  onReplyLike: (reply) => _toggleCommentLike(
                      reply, parentId: _comments[i].id),
                  onReplyToReply: (reply) => _startReply(_comments[i]),
                ),
              ),
            ),

            // Reply indicator
            if (_replyingTo != null)
              Container(
                padding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                color: AppColors.primaryLight,
                child: Row(children: [
                  const Icon(Icons.reply_rounded,
                      size: 16, color: AppColors.primary),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Replying to ${_replyingTo!.userName}',
                      style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 12,
                          color: AppColors.primaryDark,
                          fontWeight: FontWeight.w600),
                    ),
                  ),
                  GestureDetector(
                    onTap: _cancelReply,
                    child: const Icon(Icons.close_rounded,
                        size: 16, color: AppColors.grey600),
                  ),
                ]),
              ),

            // Input
            Container(
              decoration: const BoxDecoration(
                  border: Border(top: BorderSide(color: AppColors.grey200))),
              padding:
              const EdgeInsets.only(left: 14, right: 14, top: 8, bottom: 10),
              child: Row(children: [
                Expanded(
                  child: TextField(
                    controller: _ctrl,
                    focusNode: _focus,
                    maxLines: 3,
                    minLines: 1,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _sendComment(),
                    style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 13,
                        color: AppColors.black),
                    decoration: InputDecoration(
                      hintText: _replyingTo != null
                          ? 'Reply to ${_replyingTo!.userName}...'
                          : 'Write a comment...',
                      hintStyle: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 13,
                          color: AppColors.grey400),
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(20),
                        borderSide: const BorderSide(
                            color: AppColors.primaryMint, width: 1.5),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(20),
                        borderSide: const BorderSide(
                            color: AppColors.primary, width: 2),
                      ),
                      filled: true,
                      fillColor: AppColors.grey100,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: _isSending ? null : _sendComment,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: _isSending ? AppColors.grey300 : AppColors.primary,
                      shape: BoxShape.circle,
                    ),
                    child: _isSending
                        ? const Padding(
                        padding: EdgeInsets.all(10),
                        child: CircularProgressIndicator(
                            color: Colors.white, strokeWidth: 2))
                        : const Icon(Icons.send_rounded,
                        color: AppColors.white, size: 18),
                  ),
                ),
              ]),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Comment Tile ──────────────────────────────────────────────────────────────
class _CommentTile extends StatefulWidget {
  final CommentModel comment;
  final VoidCallback onReply;
  final VoidCallback onLike;
  final Function(CommentModel) onReplyLike;
  final Function(CommentModel) onReplyToReply;

  const _CommentTile({
    required this.comment,
    required this.onReply,
    required this.onLike,
    required this.onReplyLike,
    required this.onReplyToReply,
  });

  @override
  State<_CommentTile> createState() => _CommentTileState();
}

class _CommentTileState extends State<_CommentTile> {
  bool _showReplies = false;

  @override
  Widget build(BuildContext context) {
    final c = widget.comment;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Avatar(name: c.userName, photoUrl: c.userPhotoUrl, size: 34),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Comment bubble
                Container(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                  decoration: BoxDecoration(
                    color: AppColors.grey100,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(c.userName,
                          style: const TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.black)),
                      const SizedBox(height: 3),
                      Text(c.text,
                          style: const TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 13,
                              color: AppColors.grey700,
                              height: 1.4)),
                    ],
                  ),
                ),

                const SizedBox(height: 4),

                // Actions row
                Row(children: [
                  Text(c.timeAgo,
                      style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 10,
                          color: AppColors.grey500)),
                  const SizedBox(width: 12),
                  // Like
                  GestureDetector(
                    onTap: widget.onLike,
                    child: Row(children: [
                      Icon(
                        c.isLiked
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        size: 13,
                        color: c.isLiked ? Colors.red : AppColors.grey500,
                      ),
                      if (c.likeCount > 0) ...[
                        const SizedBox(width: 3),
                        Text('${c.likeCount}',
                            style: const TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 10,
                                color: AppColors.grey600)),
                      ],
                    ]),
                  ),
                  const SizedBox(width: 12),
                  // Reply
                  GestureDetector(
                    onTap: widget.onReply,
                    child: const Text('Reply',
                        style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: AppColors.primary)),
                  ),
                  // View replies toggle
                  if (c.replies.isNotEmpty) ...[
                    const SizedBox(width: 12),
                    GestureDetector(
                      onTap: () =>
                          setState(() => _showReplies = !_showReplies),
                      child: Text(
                        _showReplies
                            ? 'Hide replies'
                            : 'View ${c.replies.length} repl${c.replies.length == 1 ? 'y' : 'ies'}',
                        style: const TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: AppColors.grey600),
                      ),
                    ),
                  ],
                ]),

                // Replies
                if (_showReplies && c.replies.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Column(
                      children: c.replies
                          .map((reply) => _ReplyTile(
                        reply: reply,
                        onLike: () => widget.onReplyLike(reply),
                        onReply: () => widget.onReplyToReply(reply),
                      ))
                          .toList(),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Reply Tile ────────────────────────────────────────────────────────────────
class _ReplyTile extends StatelessWidget {
  final CommentModel reply;
  final VoidCallback onLike;
  final VoidCallback onReply;

  const _ReplyTile({
    required this.reply,
    required this.onLike,
    required this.onReply,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Avatar(name: reply.userName, photoUrl: reply.userPhotoUrl, size: 28),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
                  decoration: BoxDecoration(
                    color: AppColors.grey100,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(reply.userName,
                          style: const TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: AppColors.black)),
                      const SizedBox(height: 2),
                      Text(reply.text,
                          style: const TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 12,
                              color: AppColors.grey700,
                              height: 1.4)),
                    ],
                  ),
                ),
                const SizedBox(height: 3),
                Row(children: [
                  Text(reply.timeAgo,
                      style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 10,
                          color: AppColors.grey500)),
                  const SizedBox(width: 10),
                  GestureDetector(
                    onTap: onLike,
                    child: Row(children: [
                      Icon(
                        reply.isLiked
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        size: 12,
                        color: reply.isLiked ? Colors.red : AppColors.grey500,
                      ),
                      if (reply.likeCount > 0) ...[
                        const SizedBox(width: 3),
                        Text('${reply.likeCount}',
                            style: const TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 10,
                                color: AppColors.grey600)),
                      ],
                    ]),
                  ),
                  const SizedBox(width: 10),
                  GestureDetector(
                    onTap: onReply,
                    child: const Text('Reply',
                        style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: AppColors.primary)),
                  ),
                ]),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Avatar ────────────────────────────────────────────────────────────────────
class _Avatar extends StatelessWidget {
  final String name;
  final String? photoUrl;
  final double size;
  const _Avatar({required this.name, this.photoUrl, required this.size});

  String get _initials {
    final parts = name.trim().split(' ');
    if (parts.length >= 2) return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    return name.isNotEmpty ? name[0].toUpperCase() : '?';
  }

  Color get _color {
    const colors = [
      Color(0xFF1B5E20), Color(0xFF2E7D32), Color(0xFF1565C0),
      Color(0xFF6A1B9A), Color(0xFF4527A0), Color(0xFFAD1457),
    ];
    return colors[name.length % colors.length];
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(shape: BoxShape.circle, color: _color),
      child: photoUrl != null && photoUrl!.isNotEmpty
          ? ClipOval(
          child: Image.network(photoUrl!,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Center(
                  child: Text(_initials,
                      style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: size * 0.32,
                          fontWeight: FontWeight.w700,
                          color: Colors.white)))))
          : Center(
          child: Text(_initials,
              style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: size * 0.32,
                  fontWeight: FontWeight.w700,
                  color: Colors.white))),
    );
  }
}